import { Lock } from "lucide-react";
import { useEffect, useState } from "react";
import { Link, Navigate, useParams } from "react-router";
import { check, supabase, type Person } from "./api";
import { RecommendationRow } from "./Recommendations";
import { useStore } from "./store";
import { Empty, LinkRow, Menu, Page, PersonAvatar, PersonLabel, Section, Sheet } from "./ui";

/// Your friend list, opened from Profile.
export function FriendsPage() {
  const store = useStore();
  const [isAdding, setAdding] = useState(false);
  return (
    <Page title="Friends" back right={<button onClick={() => setAdding(true)}>Add</button>}>
      {store.friends.length === 0
        ? <Empty title="No Friends Yet">Add people to trade recommendations.</Empty>
        : <Section>{store.friends.map((f) => <LinkRow key={f.id} to={`/people/${f.id}`}><PersonLabel person={f} /></LinkRow>)}</Section>}
      {isAdding && <AddFriend onClose={() => setAdding(false)} />}
    </Page>
  );
}

const requestPages = {
  incoming: { path: "/requests", title: "Friend Requests", heading: "Friend requests" },
  outgoing: { path: "/requests/sent", title: "Requests Sent", heading: "Requests you sent" },
};
type RequestKind = keyof typeof requestPages;

/// Requests waiting on Profile: up to three, then a link to the rest.
export function Requests({ kind }: { kind: RequestKind }) {
  const store = useStore();
  const people = store.people(store[kind]);
  const { path, heading } = requestPages[kind];
  if (people.length === 0) return null;
  return (
    <Section title={heading}>
      {people.slice(0, 3).map((person) => <RequestRow key={person.id} kind={kind} person={person} />)}
      {people.length > 3 && <LinkRow to={path}>View All ({people.length})</LinkRow>}
    </Section>
  );
}

/// All of them, opened from Profile.
export function RequestsPage({ kind }: { kind: RequestKind }) {
  const store = useStore();
  const people = store.people(store[kind]);
  return (
    <Page title={requestPages[kind].title} back>
      {people.length === 0
        ? <Empty title="No Requests Waiting" />
        : <Section>{people.map((person) => <RequestRow key={person.id} kind={kind} person={person} />)}</Section>}
    </Page>
  );
}

function RequestRow({ kind, person }: { kind: RequestKind; person: Person }) {
  const store = useStore();
  return (
    <div className="row spread">
      <Link className="plain" to={`/people/${person.id}`}><PersonLabel person={person} /></Link>
      {kind === "incoming"
        ? <span className="buttons">
            <button className="pill" onClick={() => store.declineRequest(person.id)}>Decline</button>
            <button className="pill filled" onClick={() => store.acceptFriend(person.id)}>Accept</button>
          </span>
        : <button className="pill" aria-label={`Cancel request to ${person.name}`} onClick={() => store.cancelRequest(person.id)}>Cancel</button>}
    </div>
  );
}

/// People you blocked, opened from Profile.
export function BlockedPage() {
  const store = useStore();
  return (
    <Page title="Blocked" back>
      {store.blocked.length === 0
        ? <Empty title="No One Blocked">Use the ••• menu on someone's profile to block them.</Empty>
        : <Section>{store.blocked.map((person) => (
            <div key={person.id} className="row spread">
              <PersonLabel person={person} />
              <button className="pill" onClick={() => store.unblock(person.id)}>Unblock</button>
            </div>
          ))}</Section>}
    </Page>
  );
}

/// The right button for where you stand with someone who isn't a friend yet.
function FriendButton({ id, className, long }: { id: string; className: string; long?: boolean }) {
  const store = useStore();
  if (store.incoming.includes(id)) {
    return <button className={className} onClick={() => store.acceptFriend(id)}>{long ? "Accept Request" : "Accept"}</button>;
  }
  if (store.outgoing.includes(id)) {
    return long
      ? <button className={className} onClick={() => store.cancelRequest(id)}>Cancel Request</button>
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
  if (id === useStore().myID) return <Navigate to="/profile" replace />;
  return <PersonDetails key={id} id={id} />;
}

function PersonDetails({ id }: { id: string }) {
  const store = useStore();
  const [confirming, setConfirming] = useState<"unfriend" | "block" | null>(null);
  /// Undefined while loading, null when private.
  const [friendIDs, setFriendIDs] = useState<string[] | null>();
  const [failed, setFailed] = useState(false);
  const { addPeople } = store;
  const isFriend = store.isFriend(id);
  const isBlocked = store.isBlocked(id);
  const person = store.person(id);

  // Runs again when you add, remove, block or unblock them, since that changes their list.
  useEffect(() => {
    let isCurrent = true;
    (async () => {
      const ids: string[] | null = await check(supabase.rpc("friend_ids", { person: id }));
      const asked = [id, ...(ids ?? [])];
      const people: Person[] = await check(supabase.rpc("people", { ids: asked }));
      if (!isCurrent) return;
      addPeople(asked, people);
      setFriendIDs(ids);
      setFailed(false);
    })().catch(() => { if (isCurrent) setFailed(true); });
    return () => { isCurrent = false; };
  }, [id, isFriend, isBlocked]);

  if (!person) {
    return (
      <Page title="Profile" back>
        {(failed || friendIDs !== undefined) && <Empty title="Person Not Found" />}
      </Page>
    );
  }

  if (isBlocked) {
    return (
      <Page title={person.name} back>
        <div className="person header"><PersonAvatar person={person} size={48} /><span>@{person.username}</span></div>
        <Section footer={`You blocked ${person.name}. Unblocking doesn't make you friends again.`}>
          <button className="row action" onClick={() => store.unblock(id)}>Unblock</button>
        </Section>
      </Page>
    );
  }

  const theirs = store.from(id);
  const yours = store.visibleTo(id);
  const mutual = friendIDs?.filter(store.isFriend).length;
  return (
    <Page title={person.name} back right={(
      <Menu label={`Options for ${person.name}`} items={[
        ...(isFriend ? [{ label: "Unfriend", destructive: true, action: () => setConfirming("unfriend") }] : []),
        { label: "Block", destructive: true, action: () => setConfirming("block") },
      ]} />
    )}>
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
        {failed && <p className="row muted">Couldn't load this list.</p>}
        {friendIDs === null && <p className="row muted"><Lock aria-hidden /> This list is private</p>}
        {friendIDs?.length === 0 && <p className="row muted">No one yet</p>}
        {friendIDs && store.people(friendIDs).map((other) => other.id === store.myID
          ? <div key={other.id} className="row"><PersonLabel person={other} /></div>
          : <LinkRow key={other.id} to={`/people/${other.id}`}><PersonLabel person={other} /></LinkRow>)}
      </Section>

      {!isFriend && <Section><FriendButton id={id} className="row action" long /></Section>}
      {confirming && (
        <Sheet title={`${confirming === "block" ? "Block" : "Unfriend"} ${person.name}?`} onClose={() => setConfirming(null)}
          left={<button onClick={() => setConfirming(null)}>Cancel</button>}>
          <Section footer={confirming === "block"
            ? "You won't be friends, and they won't be able to find you or add you. They aren't told."
            : "You'll stop seeing each other's recommendations. They aren't told."}>
            <button className="row action destructive" onClick={() => {
              setConfirming(null);
              if (confirming === "block") store.block(id); else store.removeFriend(id);
            }}>{confirming === "block" ? "Block" : "Unfriend"}</button>
          </Section>
        </Sheet>
      )}
    </Page>
  );
}
