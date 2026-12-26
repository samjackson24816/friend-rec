import { supabase } from "./api";

/// Signs in with Google by coming straight back to this site, so Google shows this site's address
/// rather than Supabase's. Google hands back a signed note of who you are, which Supabase checks.

const saved = "google-sign-in";

export async function startGoogle() {
  const nonce = crypto.randomUUID(), state = crypto.randomUUID();
  // Google gets the nonce scrambled and Supabase gets the original, so a stolen note is no use by itself.
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(nonce));
  const hashed = [...new Uint8Array(hash)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
  localStorage.setItem(saved, JSON.stringify({ nonce, state }));
  window.location.assign("https://accounts.google.com/o/oauth2/v2/auth?" + new URLSearchParams({
    client_id: import.meta.env.VITE_GOOGLE_CLIENT_ID, redirect_uri: window.location.origin + "/",
    response_type: "id_token", scope: "openid email profile", nonce: hashed, state,
    prompt: "select_account", // Otherwise Google may reuse the last account without asking.
  }));
}

/// Finishes signing in if this page was opened by Google. False if that failed.
async function finish(): Promise<boolean> {
  const back = new URLSearchParams(window.location.hash.slice(1));
  if (!back.has("state")) return true;
  window.history.replaceState(null, "", window.location.pathname);
  const { nonce, state } = JSON.parse(localStorage.getItem(saved) ?? "{}");
  localStorage.removeItem(saved);
  if (back.get("error") === "access_denied") return true; // They changed their mind.
  const token = back.get("id_token");
  if (!token || !state || back.get("state") !== state) return false; // Not something this browser started.
  const { error } = await supabase.auth.signInWithIdToken({ provider: "google", token, nonce });
  return !error;
}

/// Started once, as the site loads.
export const isBackFromGoogle = new URLSearchParams(window.location.hash.slice(1)).has("state");
export const finished = finish().catch(() => false);
