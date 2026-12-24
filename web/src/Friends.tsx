import { Lock } from "lucide-react";
import { useEffect, useState } from "react";
import { useParams } from "react-router";
import { check, supabase, type Person } from "./api";
import { RecommendationRow } from "./Recommendations";
import { useStore } from "./store";
import { Empty, LinkRow, Page, PersonAvatar, PersonLabel, Section, Sheet } from "./ui";

/// Your friend list, opened from Profile.
export function FriendsPage() {
  const store = useStore();
  const [isAdding, setAdding] = useState(false);
  return (
    <Page title="Friends" back right={<button onClick={() => setAdding(true)}>Add</button>}>
      {store.friends.length === 0
        ? <Empty title="No Friends Yet">Add friends to trade recommendations.</Empty>
        : <Section>{store.friends.map((f) => <LinkRow key={f.id} to={`/people/${f.id}`}><PersonLabel person={f} /></LinkRow>)}</Section>}
      {isAdding && <AddFriend onClose={() => setAdding(false)} />}
    </Page>
  );
}

/// The right button for where you stand with someone who isn't a friend yet.
function FriendButton({ id, className, long }: { id: string; className: string; long?: boolean }) {
  const store = useStore();
  if (store.incoming.includes(id)) {
    return <button className={className} onClick={() => store.acceptFriend(id)}>{long ? "Accept Friend Request" : "Accept"}</button>;
  }
  if (store.outgoing.includes(id)) {
    return long
      ? <button className={className} onClick={() => store.cancelRequest(id)}>Cancel Friend Request</button>
      : <button className={className} disabled>Requested</button>;
  }
  return <button className={className} onClick={() => store.requestFriend(id)}>{long ? "Add Friend" : "Add"}</button>;
}

/// People only appear once you search for them.
export function AddFriend({ onClose }: { onClose: () => void }) {
  const store = useStore();
  const [search, setSearch] = useState("");
  const [results, setResults] = useState<Person[] | null>(null);
  const [failed, setFailed] = useState(false);
  const term = search.trim().replace(/^@/, "");

  useEffect(() => {
    setResults(null);
    setFailed(false);
    if (term.length < 2) return;
    let isCurrent = true;
    const timer = setTimeout(() => {
      check(supabase.rpc("search_people", { query: term }))
        .then((found: Person[]) => { if (isCurrent) setResults(found); }, () => { if (isCurrent) setFailed(true); });
    }, 250);
    return () => { isCurrent = false; clearTimeout(timer); };
  }, [term]);

  return (
    <Sheet title="Add Friend" onClose={onClose} right={<button className="strong" onClick={onClose}>Done</button>}>
      <input className="search" type="search" autoFocus autoCapitalize="none" autoCorrect="off" spellCheck={false}
        placeholder="Name or username" aria-label="Name or username" value={search} onChange={(e) => setSearch(e.target.value)} />
      {failed && <p className="error" role="alert">Couldn't search. Try again.</p>}
      {term.length < 2 && <p className="footer">Search for someone by name or username. They'll need to accept your request.</p>}
      {results?.length === 0 && <Empty title="No People Found" />}
      {results && results.length > 0 && (
        <Section>
          {results.map((person) => (
            <div key={person.id} className="row spread">
              <PersonLabel person={person} />
              {store.isFriend(person.id) ? <span className="muted">Friends</span> : <FriendButton id={person.id} className="pill" />}
            </div>
          ))}
        </Section>
      )}
    </Sheet>
  );
}

export function PersonPage() {
  const id = useParams().id!;
  return <PersonDetails key={id} id={id} />;
}

function PersonDetails({ id }: { id: string }) {
  const store = useStore();
  const [isConfirming, setConfirming] = useState(false);
  /// Undefined while loading, null when private.
  const [friendIDs, setFriendIDs] = useState<string[] | null>();
  const [failed, setFailed] = useState(false);
  const { addPeople } = store;
  const isFriend = store.isFriend(id);
  const person = store.person(id);

  // Runs again when you become or stop being friends, since that changes their list.
  useEffect(() => {
    let isCurrent = true;
    (async () => {
      const ids: string[] | null = await check(supabase.rpc("friend_ids", { person: id }));
      const people: Person[] = await check(supabase.rpc("people", { ids: [id, ...(ids ?? [])] }));
      if (!isCurrent) return;
      addPeople(people);
      setFriendIDs(ids);
    })().catch(() => { if (isCurrent) setFailed(true); });
    return () => { isCurrent = false; };
  }, [id, isFriend]);

  if (!person) {
    return (
      <Page title="Profile" back>
        {(failed || friendIDs !== undefined) && <Empty title="Person Not Found" />}
      </Page>
    );
  }

  const theirs = store.from(id);
  const yours = store.visibleTo(id);
  const mutual = friendIDs?.filter(store.isFriend).length;
  return (
    <Page title={person.name} back>
      <div className="person header">
        <PersonAvatar person={person} size={48} />
        <span>
          @{person.username}
          {friendIDs && <small>{friendIDs.length} {friendIDs.length === 1 ? "friend" : "friends"} · {mutual} mutual</small>}
        </span>
      </div>

      <Section title="Their recommendations">
        {theirs.length === 0 && (
          <p className="row muted">{isFriend ? "Nothing yet" : `Add ${person.name} to see their recommendations.`}</p>
        )}
        {theirs.map((rec) => <RecommendationRow key={rec.id} rec={rec} showsAuthor={false} />)}
      </Section>

      {isFriend && (
        <Section title="What they can see from you">
          {yours.length === 0 && <p className="row muted">Nothing yet</p>}
          {yours.map((rec) => <RecommendationRow key={rec.id} rec={rec} showsAuthor={false} />)}
        </Section>
      )}

      <Section title="Friends">
        {failed && <p className="row muted">Couldn't load their friends.</p>}
        {friendIDs === null && <p className="row muted"><Lock aria-hidden /> This friend list is private</p>}
        {friendIDs?.length === 0 && <p className="row muted">No friends yet</p>}
        {friendIDs && store.people(friendIDs).map((other) => other.id === store.myID
          ? <div key={other.id} className="row"><PersonLabel person={other} /></div>
          : <LinkRow key={other.id} to={`/people/${other.id}`}><PersonLabel person={other} /></LinkRow>)}
      </Section>

      <Section>
        {isFriend
          ? <button className="row action destructive" onClick={() => setConfirming(true)}>Remove Friend</button>
          : <FriendButton id={id} className="row action" long />}
      </Section>
      {isConfirming && (
        <Sheet title={`Remove ${person.name}?`} onClose={() => setConfirming(false)}
          left={<button onClick={() => setConfirming(false)}>Cancel</button>}>
          <Section footer="You'll stop seeing each other's recommendations.">
            <button className="row action destructive"
              onClick={() => { setConfirming(false); store.removeFriend(id); }}>Remove Friend</button>
          </Section>
        </Sheet>
      )}
    </Page>
  );
}
