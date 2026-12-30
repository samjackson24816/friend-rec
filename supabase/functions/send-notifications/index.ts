// Sends the notifications waiting in the database's queue. Only the database calls it, using a
// secret nobody else has. Who gets what is decided by the database, in claim_notifications().
import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";
import { message, type Notification } from "./message.ts";

// Provided by Supabase. Keeps the function running after it has answered.
declare const EdgeRuntime: { waitUntil(work: Promise<unknown>): void };

const vapidDetails = {
  publicKey: Deno.env.get("VAPID_PUBLIC_KEY") ?? "",
  privateKey: Deno.env.get("VAPID_PRIVATE_KEY") ?? "",
  // How a push service can reach whoever runs this: a website, or "mailto:" and an email address.
  subject: Deno.env.get("VAPID_SUBJECT") ?? "",
};
// Newer projects have named keys. Older ones have a single service role key.
const key = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}").default ?? Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const database = createClient(Deno.env.get("SUPABASE_URL")!, key, { auth: { persistSession: false } });

Deno.serve(async (request) => {
  const secret = request.headers.get("x-push-secret");
  if (!secret) return new Response(null, { status: 401 });
  if (Object.values(vapidDetails).some((value) => !value)) {
    console.error("Set VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY and VAPID_SUBJECT.");
    return new Response(null, { status: 503 }); // Everything stays in the queue.
  }
  const { data, error } = await claim(secret);
  if (error) {
    console.error("Couldn't collect notifications:", error.message);
    return new Response(null, { status: error.code === "42501" ? 401 : 500 });
  }
  // Answers now and sends afterwards, so the database isn't kept waiting.
  EdgeRuntime.waitUntil(sendAll(data, secret));
  return new Response(null, { status: 202 });
});

const claim = (secret: string) => database.rpc("claim_notifications", { secret });

async function sendAll(batch: Notification[] | null, secret: string) {
  // Stops well before the time limit. The database starts another run every minute if there's more.
  for (let round = 0; batch?.length && round < 5; round++) {
    await Promise.all(batch.map(send));
    ({ data: batch } = await claim(secret));
  }
}

/// Never throws. Anything not marked as finished is tried again later.
async function send(notification: Notification) {
  const { id, endpoint, p256dh, auth } = notification;
  const host = new URL(endpoint).hostname;
  try {
    // The tag and topic mean that if one is ever sent twice, the second replaces the first.
    const { headers, body } = webpush.generateRequestDetails({ endpoint, keys: { p256dh, auth } },
      JSON.stringify({ ...message(notification), tag: id }),
      { vapidDetails, TTL: 24 * 60 * 60, topic: id.replaceAll("-", "") });
    const response = await fetch(endpoint, {
      method: "POST", headers, body, redirect: "error", signal: AbortSignal.timeout(10_000),
    });
    const answer = (await response.text()).slice(0, 200);
    const gone = response.status === 404 || response.status === 410;
    if (!response.ok && !gone) return console.error(`${host} answered ${response.status}: ${answer}`);
    const { error } = await database.rpc("finish_notification", { notification: id, gone });
    if (error) console.error("Couldn't mark a notification as finished:", error.message);
  } catch (error) {
    console.error(`Couldn't send to ${host}:`, error instanceof Error ? error.message : error);
  }
}
