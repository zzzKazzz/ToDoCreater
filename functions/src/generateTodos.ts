import { FieldValue, getFirestore } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { inboxToTodos, type InboxItem } from "./gemini";

type GenerationStatus = "pending" | "generated" | "skipped";

type DayData = {
  date?: string;
  inbox?: InboxItem[];
  todos?: unknown[];
  generation?: { status?: GenerationStatus };
};

export type GenerateResult = {
  processed: number;
  skipped: number;
  failed: number;
  details: Array<{ uid: string; status: string; error?: string }>;
};

function asInbox(raw: unknown): InboxItem[] {
  if (!Array.isArray(raw)) return [];
  return raw.flatMap((row) => {
    if (!row || typeof row !== "object") return [];
    const id = String((row as { id?: unknown }).id ?? "").trim();
    const title = String((row as { title?: unknown }).title ?? "").trim();
    if (!id || !title) return [];
    const note = String((row as { note?: unknown }).note ?? "").trim();
    return [{ id, title, note: note || undefined }];
  });
}

async function sendPush(uid: string, titles: string[]): Promise<void> {
  const db = getFirestore();
  const tokenSnap = await db.collection(`users/${uid}/fcmTokens`).get();
  const entries = tokenSnap.docs.map((doc) => ({
    ref: doc.ref,
    token: String(doc.data().token ?? doc.id),
  })).filter((entry) => entry.token);

  if (entries.length === 0) return;

  const body = titles.slice(0, 3).join(" / ") || "リストを確認してください";
  const response = await getMessaging().sendEachForMulticast({
    tokens: entries.map((entry) => entry.token),
    notification: {
      title: "今日のTODOができました",
      body,
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
        },
      },
    },
  });

  const stale = entries.filter((_, index) => {
    const item = response.responses[index];
    if (item.success) return false;
    const code = item.error?.code ?? "";
    return (
      code.includes("registration-token-not-registered") ||
      code.includes("invalid-registration-token")
    );
  });

  await Promise.all(stale.map((entry) => entry.ref.delete()));
}

async function generateOne(uid: string, date: string, apiKey: string): Promise<string> {
  const db = getFirestore();
  const ref = db.doc(`users/${uid}/days/${date}`);
  const snap = await ref.get();
  if (!snap.exists) {
    return "missing";
  }

  const data = (snap.data() ?? {}) as DayData;
  if (data.generation?.status === "generated") {
    return "already";
  }

  const inbox = asInbox(data.inbox);
  if (inbox.length === 0) {
    await ref.set(
      {
        date,
        generation: {
          status: "skipped",
          generatedAt: FieldValue.serverTimestamp(),
        },
      },
      { merge: true }
    );
    return "skipped";
  }

  const generated = await inboxToTodos(apiKey, inbox);
  const createdAt = new Date();
  const todos = generated.map((todo, index) => ({
    id: `${date}-${index + 1}`,
    title: todo.title,
    completed: false,
    sourceInboxId: todo.sourceInboxId,
    createdAt,
  }));

  const committed = await db.runTransaction(async (tx) => {
    const fresh = await tx.get(ref);
    const freshData = (fresh.data() ?? {}) as DayData;
    if (freshData.generation?.status === "generated") {
      return false;
    }
    tx.set(
      ref,
      {
        date,
        todos,
        generation: {
          status: "generated",
          generatedAt: FieldValue.serverTimestamp(),
        },
      },
      { merge: true }
    );
    return true;
  });

  if (!committed) {
    return "already";
  }

  try {
    await sendPush(
      uid,
      todos.map((todo) => todo.title)
    );
  } catch (error) {
    console.error(`push failed for ${uid}`, error);
  }

  return "generated";
}

export async function generateForDate(
  date: string,
  apiKey: string,
  onlyUid?: string
): Promise<GenerateResult> {
  const db = getFirestore();
  const uids: string[] = [];

  if (onlyUid) {
    uids.push(onlyUid);
  } else {
    const users = await db.collection("users").get();
    users.forEach((doc) => uids.push(doc.id));
  }

  const result: GenerateResult = {
    processed: 0,
    skipped: 0,
    failed: 0,
    details: [],
  };

  for (const uid of uids) {
    try {
      const status = await generateOne(uid, date, apiKey);
      if (status === "generated") {
        result.processed += 1;
      } else {
        result.skipped += 1;
      }
      result.details.push({ uid, status });
    } catch (error) {
      result.failed += 1;
      const message = error instanceof Error ? error.message : String(error);
      console.error(`generate failed for ${uid}`, error);
      result.details.push({ uid, status: "failed", error: message });
    }
  }

  return result;
}
