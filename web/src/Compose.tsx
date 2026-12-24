import { useEffect, useRef, useState } from "react";
import { supabase, type Recommendation } from "./api";
import { guessType, mediaTypes, parseLink, siteName, type MediaType } from "./media";
import { useStore } from "./store";
import { PersonLabel, Section, Sheet } from "./ui";

/// The form for a new recommendation, or for editing one of your own.
export function Compose({ editing, onClose, onPost }: {
  editing?: Recommendation; onClose: () => void; onPost: () => void;
}) {
  const store = useStore();
  const [link, setLink] = useState(editing?.url ?? "");
  const [title, setTitle] = useState(editing?.title ?? "");
  /// Unset until you pick a type. Until then the link decides.
  const [pickedType, setPickedType] = useState<MediaType | undefined>(editing?.type);
  const [note, setNote] = useState(editing?.note ?? "");
  const [allFriends, setAllFriends] = useState(editing?.all_friends ?? true);
  const [selected, setSelected] = useState(() => new Set(editing?.recipients.map((r) => r.person_id)));
  const [isSaving, setSaving] = useState(false);
  const [failed, setFailed] = useState(false);

  const url = parseLink(link);
  const address = url?.href;
  const type = pickedType ?? (url ? guessType(url) : "other");
  const hasBadLink = link.trim() !== "" && !url;
  // Leaves out people who were picked earlier but aren't friends any more.
  const chosen = store.friends.filter((f) => selected.has(f.id)).map((f) => f.id);
  const canPost = !hasBadLink && (url || title.trim()) && note.trim() && (allFriends || chosen.length > 0) && !isSaving;
  const [start] = useState(() => JSON.stringify([link, title, note, type, allFriends, chosen]));
  const hasChanges = start !== JSON.stringify([link, title, note, type, allFriends, chosen]);

  // Fills in the page's title once typing pauses, unless you wrote your own.
  const titleNow = useRef(title);
  titleNow.current = title;
  const fetchedTitle = useRef<string | null>(null);
  useEffect(() => {
    if (fetchedTitle.current !== null && titleNow.current === fetchedTitle.current) {
      setTitle("");
      titleNow.current = "";
    }
    fetchedTitle.current = null;
    if (!address || titleNow.current) return;
    let isCurrent = true;
    const timer = setTimeout(async () => {
      const { data } = await supabase.functions.invoke("page-title", { body: { url: address } });
      if (!isCurrent || !data?.title || titleNow.current) return;
      fetchedTitle.current = data.title;
      setTitle(data.title);
    }, 700);
    return () => { isCurrent = false; clearTimeout(timer); };
  }, [address]);

  async function save() {
    if (!canPost) return;
    setSaving(true);
    setFailed(false);
    const saved = await store.save(editing?.id ?? null, {
      type, url: address ?? null, title: title.trim() || siteName(address!), note: note.trim(),
      all_friends: allFriends, recipients: allFriends ? [] : chosen,
    });
    setSaving(false);
    if (!saved) return setFailed(true);
    onClose();
    if (!editing) onPost();
  }

  return (
    <Sheet title={editing ? "Edit Recommendation" : "New Recommendation"} onClose={onClose} keepOpen={hasChanges}
      left={<button onClick={onClose}>Cancel</button>}
      right={<button className="strong" disabled={!canPost} onClick={save}>{editing ? "Save" : "Post"}</button>}>
      {failed && <p className="error" role="alert">That didn't save. Try again.</p>}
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
      <Section footer={allFriends ? "Friends you add later will see this too." : "Only the friends you select will see this."}>
        <label className="row spread">Share with
          <select value={allFriends ? "all" : "some"} onChange={(e) => setAllFriends(e.target.value === "all")}>
            <option value="all">All Friends</option>
            <option value="some">Specific Friends</option>
          </select>
        </label>
      </Section>
      {!allFriends && (
        <Section title="Friends">
          {store.friends.length === 0 && <p className="row muted">Add friends to share with them.</p>}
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
    </Sheet>
  );
}
