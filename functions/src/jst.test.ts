import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { isValidDateKey, jstDateString } from "./jst";

describe("jstDateString", () => {
  it("formats a known instant as JST calendar date", () => {
    // 2026-08-27 16:00 UTC == 2026-08-28 01:00 JST
    const date = new Date("2026-08-27T16:00:00.000Z");
    assert.equal(jstDateString(date), "2026-08-28");
  });

  it("stays on the previous JST day before midnight Tokyo", () => {
    // 2026-08-27 14:59 UTC == 2026-08-27 23:59 JST
    const date = new Date("2026-08-27T14:59:00.000Z");
    assert.equal(jstDateString(date), "2026-08-27");
  });

  it("adds days on the JST calendar", () => {
    const date = new Date("2026-08-27T16:00:00.000Z");
    assert.equal(jstDateString(date, 1), "2026-08-29");
  });

  it("validates date keys", () => {
    assert.equal(isValidDateKey("2026-08-28"), true);
    assert.equal(isValidDateKey("08-28"), false);
  });
});
