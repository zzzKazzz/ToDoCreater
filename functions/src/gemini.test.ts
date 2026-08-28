import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { fallbackTodos, parseTodosResponse } from "./gemini";

const items = [
  { id: "a", title: "資料", note: "数字が古い" },
  { id: "b", title: "田中さんにメール" },
];

describe("parseTodosResponse", () => {
  it("reads JSON todos and keeps known source ids", () => {
    const text = JSON.stringify({
      todos: [
        { title: "提案資料の数字を更新する", sourceInboxId: "a" },
        { title: "田中さんにメールを送る", sourceInboxId: "b" },
      ],
    });
    const todos = parseTodosResponse(text, items);
    assert.equal(todos.length, 2);
    assert.equal(todos[0].sourceInboxId, "a");
    assert.equal(todos[1].title, "田中さんにメールを送る");
  });

  it("strips markdown fences", () => {
    const text = "```json\n{\"todos\":[{\"title\":\"確認する\",\"sourceInboxId\":\"a\"}]}\n```";
    const todos = parseTodosResponse(text, items);
    assert.equal(todos[0].title, "確認する");
  });

  it("falls back when JSON is invalid", () => {
    const todos = parseTodosResponse("not-json", items);
    assert.deepEqual(todos, fallbackTodos(items));
  });

  it("caps at twice the inbox size", () => {
    const many = {
      todos: Array.from({ length: 10 }, (_, i) => ({
        title: `作業${i}`,
        sourceInboxId: "a",
      })),
    };
    const todos = parseTodosResponse(JSON.stringify(many), items);
    assert.equal(todos.length, 4);
  });
});
