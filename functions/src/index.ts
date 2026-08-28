import { initializeApp } from "firebase-admin/app";
import { defineSecret } from "firebase-functions/params";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { setGlobalOptions } from "firebase-functions/v2";
import { generateForDate } from "./generateTodos";
import { isValidDateKey, jstDateString } from "./jst";

initializeApp();
setGlobalOptions({ region: "asia-northeast1" });

const geminiApiKey = defineSecret("GEMINI_API_KEY");

export const generateTodosScheduled = onSchedule(
  {
    schedule: "0 8 * * *",
    timeZone: "Asia/Tokyo",
    secrets: [geminiApiKey],
    timeoutSeconds: 120,
    memory: "256MiB",
  },
  async () => {
    const date = jstDateString();
    const result = await generateForDate(date, geminiApiKey.value());
    console.log("generateTodosScheduled", date, result);
  }
);

export const generateTodosNow = onCall(
  {
    secrets: [geminiApiKey],
    timeoutSeconds: 120,
  },
  async (request) => {
    if (!request.auth?.uid) {
      throw new HttpsError("unauthenticated", "サインインしてください");
    }

    const requested = request.data?.date;
    const date =
      typeof requested === "string" && isValidDateKey(requested)
        ? requested
        : jstDateString();

    return generateForDate(date, geminiApiKey.value(), request.auth.uid);
  }
);
