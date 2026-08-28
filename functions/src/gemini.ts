export type InboxItem = {
  id: string;
  title: string;
  note?: string;
};

export type GeneratedTodo = {
  title: string;
  sourceInboxId: string;
};

const MODEL = "gemini-2.5-flash";

export function buildPrompt(items: InboxItem[]): string {
  const lines = items
    .map((item) => {
      const note = item.note?.trim() ? ` / メモ: ${item.note.trim()}` : "";
      return `- id=${item.id} ${item.title.trim()}${note}`;
    })
    .join("\n");

  return `あなたは、ユーザーが夜に書き溜めた「明日やること置き場」を、朝に取りかかれる TODO に変換する。

ルール:
- 出力は日本語
- 各 TODO は短い1行で、動詞で終わる（例: 「提案資料の下書きを書く」）
- 置き場にない作業を作り出さない
- 曖昧なら一段だけ具体化する
- 1件が複数作業なら分割してよい
- TODO 数は置き場件数の2倍まで
- 会議・移動そのものなど、予定そのものは TODO にしない

置き場:
${lines}

JSON だけ返す:
{"todos":[{"title":"string","sourceInboxId":"string"}]}`;
}

export function parseTodosResponse(text: string, items: InboxItem[]): GeneratedTodo[] {
  const cleaned = text
    .replace(/^```(?:json)?\s*/i, "")
    .replace(/\s*```$/i, "")
    .trim();

  let parsed: unknown;
  try {
    parsed = JSON.parse(cleaned);
  } catch {
    return fallbackTodos(items);
  }

  const todosRaw =
    parsed &&
    typeof parsed === "object" &&
    Array.isArray((parsed as { todos?: unknown }).todos)
      ? (parsed as { todos: unknown[] }).todos
      : [];

  const inboxIds = new Set(items.map((item) => item.id));
  const todos: GeneratedTodo[] = [];

  for (const row of todosRaw) {
    if (!row || typeof row !== "object") continue;
    const title = String((row as { title?: unknown }).title ?? "").trim();
    if (!title) continue;
    const sourceInboxId = String((row as { sourceInboxId?: unknown }).sourceInboxId ?? "").trim();
    todos.push({
      title,
      sourceInboxId: inboxIds.has(sourceInboxId) ? sourceInboxId : items[0]?.id ?? "",
    });
  }

  const max = Math.max(items.length * 2, items.length);
  const sliced = todos.slice(0, max);
  return sliced.length > 0 ? sliced : fallbackTodos(items);
}

export function fallbackTodos(items: InboxItem[]): GeneratedTodo[] {
  return items
    .filter((item) => item.title.trim())
    .map((item) => ({ title: item.title.trim(), sourceInboxId: item.id }));
}

export async function inboxToTodos(
  apiKey: string,
  items: InboxItem[]
): Promise<GeneratedTodo[]> {
  if (items.length === 0) {
    return [];
  }

  const response = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${MODEL}:generateContent?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        contents: [{ role: "user", parts: [{ text: buildPrompt(items) }] }],
        generationConfig: {
          temperature: 0.3,
          responseMimeType: "application/json",
        },
      }),
    }
  );

  if (!response.ok) {
    const body = await response.text();
    throw new Error(`Gemini error ${response.status}: ${body}`);
  }

  const json = (await response.json()) as {
    candidates?: Array<{ content?: { parts?: Array<{ text?: string }> } }>;
  };
  const text = json.candidates?.[0]?.content?.parts?.map((part) => part.text ?? "").join("") ?? "";
  return parseTodosResponse(text, items);
}
