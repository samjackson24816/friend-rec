import { message, shorten, type Notification } from "./message.ts";

const equal = (a: unknown, b: unknown, what: string) => {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${what}: got ${JSON.stringify(a)}`);
};
const base: Notification = {
  id: "1", endpoint: "", p256dh: "", auth: "", kind: "request", actor: "maya", name: "Maya Torres", rec: null, title: null, comment: null,
};

Deno.test("what each kind says and opens", () => {
  equal(message(base), { title: "Maya Torres sent you a friend request", path: "/profile" }, "request");
  equal(message({ ...base, kind: "accept" }), { title: "Maya Torres accepted your friend request", path: "/people/maya" }, "accept");
  equal(message({ ...base, kind: "recommendation", rec: "r", title: "Spirited Away" }),
    { title: "Maya Torres recommended Spirited Away", path: "/recs/r" }, "recommendation");
  equal(message({ ...base, kind: "comment", rec: "r", title: "The Bear", comment: "Episode\n\nseven!" }),
    { title: "Maya Torres commented on The Bear", body: "Episode seven!", path: "/recs/r" }, "comment");
});

Deno.test("long text is cut short", () => {
  equal(shorten("exactly 10", 10), "exactly 10", "fits");
  equal(shorten("one two three", 9), "one two…", "no space before the dots");
  equal(shorten("👀👀👀👀", 3), "👀👀…", "whole emoji");
  equal([...message({ ...base, kind: "recommendation", rec: "r", title: "x".repeat(300) }).title].length, 84, "long title");
});
