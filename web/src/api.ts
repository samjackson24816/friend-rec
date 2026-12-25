import { createClient } from "@supabase/supabase-js";
import type { MediaType } from "./media";

const url = import.meta.env.VITE_SUPABASE_URL;
const key = import.meta.env.VITE_SUPABASE_KEY;
if (!url || !key) throw new Error("Set VITE_SUPABASE_URL and VITE_SUPABASE_KEY.");

/// The key is public by design. The database rules decide what each person can see.
export const supabase = createClient(url, key);

export type Person = {
  id: string;
  name: string;
  username: string;
  photo_path: string | null;
  /// When false, other people can't see who this person is friends with.
  shows_friends: boolean;
};

export type Reaction = "eyes" | "heart";
/// Spoken names are for screen readers only, never shown.
export const reactions: { kind: Reaction; emoji: string; spokenName: string }[] = [
  { kind: "eyes", emoji: "👀", spokenName: "Tried it" },
  { kind: "heart", emoji: "❤️", spokenName: "Loved it" },
];

export type Comment = { id: string; author_id: string; body: string; created_at: string };

export type Recommendation = {
  id: string;
  author_id: string;
  type: MediaType;
  url: string | null;
  title: string;
  note: string;
  all_friends: boolean;
  created_at: string;
  /// Always empty on other people's: only the author can read it.
  recipients: { person_id: string }[];
  reactions: { person_id: string; kind: Reaction }[];
  comments: Comment[];
  /// Only ever holds your own.
  archives: { person_id: string }[];
};

export type Draft = Pick<Recommendation, "type" | "url" | "title" | "note" | "all_friends"> & { recipients: string[] };

export const recommendationColumns =
  "id, author_id, type, url, title, note, all_friends, created_at, recipients:recommendation_recipients(person_id), " +
  "reactions(person_id, kind), comments(id, author_id, body, created_at), archives(person_id)";

export const photoURL = (path: string) => supabase.storage.from("photos").getPublicUrl(path).data.publicUrl;

export const cleanUsername = (text: string) => text.trim().toLowerCase().replace(/^@/, "");

/// What's wrong with a cleaned username, if anything. The database has the same rule.
export const usernameProblem = (username: string) =>
  !/^[a-z0-9._]*$/.test(username) ? "Use only letters, numbers, periods and underscores."
    : username.length < 3 || username.length > 20 ? "Use 3 to 20 characters." : null;

/// What to say when saving a profile fails.
export const profileError = (error: unknown, username: string) =>
  (error as { code?: string }).code === "23505" ? `@${username} is taken.` : "That didn't save. Try again.";

/// Unwraps a Supabase result, turning its error into a thrown one.
export async function check<T>(request: PromiseLike<{ data: T; error: { message: string; code?: string } | null }>) {
  const { data, error } = await request;
  if (error) throw Object.assign(new Error(error.message), { code: error.code });
  return data;
}
