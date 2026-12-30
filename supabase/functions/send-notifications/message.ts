/// One row from claim_notifications().
export type Notification = {
  id: string; endpoint: string; p256dh: string; auth: string;
  kind: "request" | "accept" | "comment" | "recommendation";
  /// Who did it.
  actor: string; name: string;
  /// The recommendation, for comments and recommendations.
  rec: string | null; title: string | null; comment: string | null;
};

/// What web/public/sw.js shows, and the page it opens.
export function message({ kind, actor, name, rec, title, comment }: Notification) {
  switch (kind) {
    case "request": return { title: `${name} sent you a friend request`, path: "/profile" };
    case "accept": return { title: `${name} accepted your friend request`, path: `/people/${actor}` };
    case "comment": return { title: `${name} commented on ${shorten(title!, 60)}`, body: shorten(comment!, 120), path: `/recs/${rec}` };
    case "recommendation": return { title: `${name} recommended ${shorten(title!, 60)}`, path: `/recs/${rec}` };
  }
}

/// Puts text on one line and cuts it off if it's long. Spreading keeps an emoji at the cutoff whole.
export function shorten(text: string, length: number): string {
  const letters = [...text.replace(/\s+/g, " ").trim()];
  return letters.length > length ? letters.slice(0, length - 1).join("").trimEnd() + "…" : letters.join("");
}
