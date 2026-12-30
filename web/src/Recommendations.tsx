import { ArrowUp, Link as LinkIcon, Lock, MessageCircle, Users } from "lucide-react";
import { useEffect, useRef, useState } from "react";
import { Link, useParams } from "react-router";
import { reactions, type Recommendation } from "./api";
import { useEdit } from "./App";
import { mediaTypes, siteName } from "./media";
import { useStore } from "./store";
import { Empty, listNames, Menu, Page, PersonAvatar, Section, Time } from "./ui";

/// One recommendation in a list. Selecting anywhere that isn't a button opens its own page.
/// With `full`, it is that page: nothing is cut short and there is no menu.
export function RecommendationRow({ rec, showsAuthor = true, full = false }: {
  rec: Recommendation; showsAuthor?: boolean; full?: boolean;
}) {
  const store = useStore();
  const edit = useEdit();
  const isMine = rec.author_id === store.myID;
  const author = store.person(rec.author_id);
  const { label, icon: TypeIcon } = mediaTypes[rec.type];

  // Authors see the full audience. Recipients only learn that it was limited, not who else got it.
  const recipients = store.people(rec.recipients.map((r) => r.person_id)).map((p) => p.name);
  const audience = rec.all_friends ? (isMine ? "Everyone" : null)
    : isMine ? listNames(recipients) || "Specific people" : "Shared with specific people";

  return (
    <article className={full ? "rec full" : "rec"}>
      <div className="meta">
        {showsAuthor && author && (
          full && !isMine
            ? <Link className="author" to={`/people/${author.id}`}><PersonAvatar person={author} size={24} /> {author.name}</Link>
            : <span className="author"><PersonAvatar person={author} size={24} /> {author.name}</span>
        )}
        <span className="when">
          <Time date={rec.created_at} />
          {!full && (
            <Menu label={`Options for ${rec.title}`} items={isMine
              ? [{ label: "Edit", action: () => edit(rec) },
                 { label: "Delete", destructive: true, action: () => store.remove(rec) }]
              : [{ label: store.isArchived(rec) ? "Unarchive" : "Archive", action: () => store.toggleArchived(rec) }]} />
          )}
        </span>
      </div>
      <h3>{full ? rec.title : <Link className="stretched" to={`/recs/${rec.id}`}>{rec.title}</Link>}</h3>
      <p className="detail"><TypeIcon aria-hidden /> {label}</p>
      <p className="note">{rec.note}</p>
      {rec.url && (
        <a className="detail site" href={rec.url} target="_blank" rel="noopener noreferrer">
          <LinkIcon aria-hidden /> <span>{siteName(rec.url)}</span>
        </a>
      )}
      {audience && <p className="detail">{rec.all_friends ? <Users aria-hidden /> : <Lock aria-hidden />} {audience}</p>}
      <div className="reactions">
        {reactions.map(({ kind, emoji, spokenName }) => {
          const people = rec.reactions.filter((r) => r.kind === kind);
          const isOn = people.some((r) => r.person_id === store.myID);
          if (isMine) {
            return people.length > 0 && <span key={kind} role="img" aria-label={`${spokenName}: ${people.length}`}>{emoji} {people.length}</span>;
          }
          return (
            <button key={kind} className={`reaction ${kind}`} aria-pressed={isOn} aria-label={`${spokenName}: ${people.length}`}
              onClick={() => store.toggleReaction(rec, kind)}>
              <span className="emoji">{emoji}</span>{people.length > 0 && ` ${people.length}`}
            </button>
          );
        })}
        <span className="detail" aria-label={`Comments: ${rec.comments.length}`} role="img">
          <MessageCircle aria-hidden /> {rec.comments.length || "Comment"}
        </span>
      </div>
    </article>
  );
}

export function RecommendationPage() {
  const store = useStore();
  const edit = useEdit();
  const rec = store.rec(useParams().id!);

  if (!rec) {
    return (
      <Page title="Recommendation" back>
        <Empty title="Recommendation Unavailable">It was deleted or is no longer shared with you.</Empty>
      </Page>
    );
  }

  return (
    <Page title={rec.title} back right={rec.author_id === store.myID
      ? <button onClick={() => edit(rec)}>Edit</button>
      : <button onClick={() => store.toggleArchived(rec)}>{store.isArchived(rec) ? "Unarchive" : "Archive"}</button>}>
      <Section><RecommendationRow rec={rec} full /></Section>
      {rec.reactions.length > 0 && (
        <Section>
          {reactions.map(({ kind, emoji, spokenName }) => {
            const names = store.people(rec.reactions.filter((r) => r.kind === kind).map((r) => r.person_id)).map((p) => p.name);
            return names.length > 0 && (
              <p key={kind} className="row"><span role="img" aria-label={spokenName}>{emoji}</span> {listNames(names)}</p>
            );
          })}
        </Section>
      )}
      <Comments key={rec.id} rec={rec} />
    </Page>
  );
}

function Comments({ rec }: { rec: Recommendation }) {
  const store = useStore();
  const [draft, setDraft] = useState(store.commentDrafts.get(rec.id) ?? "");
  const [isSending, setSending] = useState(false);
  const end = useRef<HTMLDivElement>(null);
  const count = useRef(rec.comments.length);

  useEffect(() => { store.commentDrafts.set(rec.id, draft); }, [draft]);

  useEffect(() => {
    if (rec.comments.length > count.current) end.current?.scrollIntoView({ behavior: "smooth", block: "end" });
    count.current = rec.comments.length;
  }, [rec.comments.length]);

  async function send() {
    if (!draft.trim() || isSending) return;
    setSending(true);
    setDraft(""); // Now, so anything typed while it sends is kept.
    if (!await store.addComment(rec, draft)) setDraft((newer) => (newer ? `${draft}\n${newer}` : draft));
    setSending(false);
  }

  return (
    <section className="comments">
      <h2>Comments</h2>
      {rec.comments.length === 0 && <p className="footer">No comments yet</p>}
      {rec.comments.map((comment) => {
        const author = store.person(comment.author_id);
        return (
          <div className="comment" key={comment.id}>
            <PersonAvatar person={author} />
            <div>
              <p className="byline">{author && author.id !== store.myID
                ? <Link className="plain" to={`/people/${author.id}`}><strong>{author.name}</strong></Link>
                : <strong>{author?.name ?? "Unknown"}</strong>} <Time date={comment.created_at} short /></p>
              <p className="body">{comment.body}</p>
            </div>
            {store.canDelete(comment, rec) && (
              <Menu label="Comment options"
                items={[{ label: "Delete", destructive: true, action: () => store.removeComment(comment) }]} />
            )}
          </div>
        );
      })}
      <div ref={end} className="end" />
      <form className="composer" onSubmit={(e) => { e.preventDefault(); send(); }}>
        <textarea rows={1} placeholder="Add a comment" aria-label="Add a comment" maxLength={2000} value={draft}
          onChange={(e) => setDraft(e.target.value)}
          onKeyDown={(e) => { if (e.key === "Enter" && (e.metaKey || e.ctrlKey)) send(); }} />
        <button aria-label="Send" disabled={!draft.trim() || isSending}><ArrowUp aria-hidden /></button>
      </form>
    </section>
  );
}
