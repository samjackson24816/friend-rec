// Returns the title of a web page, since a browser can't read other sites itself.
// Only signed-in people can call it, and it refuses private and internal addresses.
import { createClient } from "npm:@supabase/supabase-js@2";
import { blockedAddress, decodeEntities, publicHost, titleFrom } from "./rules.ts";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
};
const reply = (title: string | null, status = 200) => Response.json({ title }, { status, headers: cors });
const maxBytes = 512 * 1024;

Deno.serve(async (request) => {
  if (request.method === "OPTIONS") return new Response(null, { headers: cors });
  if (request.method !== "POST") return reply(null, 405);

  const token = request.headers.get("Authorization")?.replace(/^Bearer /i, "") ?? "";
  const key = request.headers.get("apikey") ?? Deno.env.get("SUPABASE_ANON_KEY")!;
  const { data } = await createClient(Deno.env.get("SUPABASE_URL")!, key).auth.getUser(token);
  if (!data?.user) return reply(null, 401);

  try {
    const { url } = await request.json();
    return reply(await fetchTitle(new URL(url)));
  } catch {
    return reply(null); // No title is fine. The person can type one.
  }
});

async function fetchTitle(url: URL): Promise<string | null> {
  const signal = AbortSignal.timeout(6000);

  // YouTube pages don't reliably include the video's title, so ask YouTube's own lookup.
  if (/(^|\.)(youtube\.com|youtu\.be)$/.test(url.hostname)) {
    const lookup = "https://www.youtube.com/oembed?format=json&url=" + encodeURIComponent(url.href);
    const response = await fetch(lookup, { signal, redirect: "error" });
    if (response.ok) return (await response.json()).title ?? null;
    await response.body?.cancel();
  }

  // Follow redirects by hand, so each address is checked before it is opened.
  for (let hop = 0; hop < 5; hop++) {
    await assertPublic(url, signal);
    const response = await fetch(url, {
      signal,
      redirect: "manual",
      headers: { "User-Agent": "Mozilla/5.0 (compatible; FriendRec/1.0)", Accept: "text/html" },
    });
    const next = response.headers.get("location");
    if (response.status >= 300 && response.status < 400 && next) {
      await response.body?.cancel();
      url = new URL(next, url);
      continue;
    }
    if (!response.ok || !/html/i.test(response.headers.get("content-type") ?? "")) {
      await response.body?.cancel();
      return null;
    }
    const title = titleFrom(await readStart(response));
    // Spreading keeps an emoji at the cutoff whole.
    return title ? [...decodeEntities(title).replace(/\s+/g, " ").trim()].slice(0, 300).join("") || null : null;
  }
  return null;
}

/// Looks the name up over HTTPS and refuses it if any answer is a private address.
async function assertPublic(url: URL, signal: AbortSignal) {
  if (!publicHost(url)) throw new Error("Address not allowed");
  const answers = await Promise.all(["A", "AAAA"].map(async (type) => {
    const response = await fetch(
      `https://cloudflare-dns.com/dns-query?name=${encodeURIComponent(url.hostname)}&type=${type}`,
      { signal, headers: { Accept: "application/dns-json" } },
    );
    const { Answer = [] } = await response.json();
    return Answer.filter((a: { type: number }) => a.type === 1 || a.type === 28).map((a: { data: string }) => a.data);
  }));
  const addresses: string[] = answers.flat();
  if (!addresses.length || addresses.some(blockedAddress)) throw new Error("Address not allowed");
}

/// Titles are near the top, so stop early instead of downloading a huge page.
async function readStart(response: Response): Promise<string> {
  const charset = /charset=["']?([\w-]+)/i.exec(response.headers.get("content-type") ?? "")?.[1] ?? "utf-8";
  let decoder: TextDecoder;
  try { decoder = new TextDecoder(charset); } catch { decoder = new TextDecoder(); }
  let text = "", size = 0;
  for await (const chunk of response.body ?? []) {
    text += decoder.decode(chunk, { stream: true });
    size += chunk.length;
    if (size > maxBytes || /<\/head>/i.test(text)) break;
  }
  return text;
}
