import { useEffect, useRef, useState } from "react";
import { useNavigate, useOutletContext } from "react-router";
import { supabase, type Recommendation } from "./api";
import { guessType, mediaTypes, parseLink, siteName, type MediaType } from "./media";
import { useStore } from "./store";
import { Page, PersonLabel, Section, Sheet } from "./ui";

/// A title that was filled in from a link rather than typed.
type Fetched = { address: string; title: string };

/// What's typed on the Add tab, kept while you look at other tabs.
export type Draft = {
  link: string; title: string; fetched: Fetched | null; pickedType?: MediaType; note: string; allFriends: boolean; selected: Set<string>;
};
export type DraftRef = { current: Draft | null };

/// The Add tab.
export function AddPage() {
  const draft = useOutletContext<DraftRef>();
  const navigate = useNavigate();
  const [attempt, setAttempt] = useState(0);
  return <Compose key={attempt} draft={draft}
    onClose={() => { draft.current = null; setAttempt(attempt + 1); }}
    onSaved={() => { draft.current = null; navigate("/"); }} />;
}

/// The form for a new recommendation, as a page, or for editing one of your own, over the current page.
export function Compose({ editing, draft, onClose, onSaved }: {
  editing?: Recommendation; draft?: DraftRef; onClose: () => void; onSaved: () => void;
}) {
  const store = useStore();
  const kept = draft?.current;
  const [link, setLink] = useState(kept?.link ?? editing?.url ?? "");
  const [title, setTitle] = useState(kept?.title ?? editing?.title ?? "");
  /// Unset until you pick a type. Until then the link decides.
  const [pickedType, setPickedType] = useState<MediaType | undefined>(kept?.pickedType ?? editing?.type);
  const [note, setNote] = useState(kept?.note ?? editing?.note ?? "");
  const [allFriends, setAllFriends] = useState(kept?.allFriends ?? editing?.all_friends ?? true);
  const [selected, setSelected] = useState(() => kept?.selected ?? new Set(editing?.recipients.map((r) => r.person_id)));
  const [isSaving, setSaving] = useState(false);

  const url = parseLink(link);
  const address = url?.href;
  const type = pickedType ?? (url ? guessType(url) : "other");
  const hasBadLink = link.trim() !== "" && !url;
  // Leaves out people who were picked earlier but aren't friends any more.
  const chosen = store.friends.filter((f) => selected.has(f.id)).map((f) => f.id);
  const canPost = !hasBadLink && (url || title.trim()) && note.trim() && (allFriends || chosen.length > 0) && !isSaving;
  const [start] = useState(() => JSON.stringify([link, title, note, type, allFriends, chosen]));
  const hasChanges = start !== JSON.stringify([link, title, note, type, allFriends, chosen]);

  const isEmpty = !link && !title && !note && !pickedType && allFriends;
  const fetched = useRef(kept?.fetched ?? null);
  useEffect(() => {
    if (draft) draft.current = { link, title, fetched: fetched.current, pickedType, note, allFriends, selected };
  }, [draft, link, title, pickedType, note, allFriends, selected]);

  // Fills in the page's title once typing pauses, unless you wrote your own.
  const titleNow = useRef(title);
  titleNow.current = title;
  useEffect(() => {
    if (fetched.current && fetched.current.address === address) return; // Back from another tab.
    if (fetched.current && titleNow.current === fetched.current.title) {
      setTitle("");
      titleNow.current = "";
    }
    fetched.current = null;
    if (!address || titleNow.current) return;
    let isCurrent = true;
    const timer = setTimeout(async () => {
      const { data } = await supabase.functions.invoke("page-title", { body: { url: address } });
      if (!isCurrent || !data?.title || titleNow.current) return;
      fetched.current = { address, title: data.title };
      setTitle(data.title);
    }, 700);
    return () => { isCurrent = false; clearTimeout(timer); };
  }, [address]);

  async function save() {
    if (!canPost) return;
    setSaving(true);
    const saved = await store.save(editing?.id ?? null, {
      type, url: address ?? null, title: title.trim() || siteName(address!), note: note.trim(),
      all_friends: allFriends, recipients: allFriends ? [] : chosen,
    });
    setSaving(false);
    if (saved) onSaved();
  }

  const saveButton = <button className="strong" disabled={!canPost} onClick={save}>{editing ? "Save" : "Post"}</button>;
  const form = (
    <>
      <Section footer={hasBadLink ? "Enter a web link, like example.com/article." : "Add a link, or just type a title."}>
        <input className="row" type="text" inputMode="url" autoCapitalize="none" autoCorrect="off" spellCheck={false} maxLength={2000}
          placeholder="Link (optional)" aria-label="Link (optional)" value={link} onChange={(e) => setLink(e.target.value)} />
        <input className="row" placeholder="Title" aria-label="Title" maxLength={300}
          value={title} onChange={(e) => setTitle(e.target.value)} />
        <label className="row spread">Type
          <select value={type} onChange={(e) => setPickedType(e.target.value as MediaType)}>
            {Object.entries(mediaTypes).map(([value, { label }]) => <option key={value} value={value}>{label}</option>)}
          </select>
        </label>
      </Section>
      <Section title="Why you recommend it">
        <textarea className="row" rows={4} placeholder="What did you like about it?" aria-label="Why you recommend it"
          maxLength={5000} value={note} onChange={(e) => setNote(e.target.value)} />
      </Section>
      <Section footer={allFriends ? "People you add later will see this too." : "Only the people you select will see this."}>
        <label className="row spread">Share with
          <select value={allFriends ? "all" : "some"} onChange={(e) => setAllFriends(e.target.value === "all")}>
            <option value="all">Everyone</option>
            <option value="some">Specific People</option>
          </select>
        </label>
      </Section>
      {!allFriends && (
        <Section title="People">
          {store.friends.length === 0 && <p className="row muted">Add people to share with them.</p>}
          {store.friends.map((friend) => (
            <label key={friend.id} className="row spread">
              <PersonLabel person={friend} />
              <input type="checkbox" className="check" checked={selected.has(friend.id)} onChange={() => {
                const next = new Set(selected);
                if (!next.delete(friend.id)) next.add(friend.id);
                setSelected(next);
              }} />
            </label>
          ))}
        </Section>
      )}
    </>
  );

  if (!editing) {
    return (
      <Page title="New Recommendation" right={saveButton}
        left={!isEmpty && <button disabled={isSaving} onClick={onClose}>Clear</button>}>{form}</Page>
    );
  }
  return (
    <Sheet title="Edit Recommendation" onClose={onClose} keepOpen={hasChanges}
      left={<button onClick={onClose}>Cancel</button>} right={saveButton}>{form}</Sheet>
  );
}
