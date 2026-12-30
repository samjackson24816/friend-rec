import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import {
  check, recommendationColumns, supabase,
  type Comment, type Draft, type Person, type Reaction, type Recommendation,
} from "./api";
import { signOut } from "./push";

type Data = {
  people: Record<string, Person>;
  friendIDs: string[];
  /// People who asked to be your friend, oldest first.
  incoming: string[];
  /// People you asked.
  outgoing: string[];
  /// People you blocked. You can't tell who blocked you.
  blocked: string[];
  /// Everything the database lets you see, newest first.
  recs: Recommendation[];
};

const loadProblem = "Couldn't load. Check your connection.";

/// Adds the people found, and drops any that were asked for but aren't there, such as someone who blocked you.
function withPeople(old: Data["people"] | undefined, asked: string[], found: Person[]) {
  const people = { ...old };
  for (const id of asked) delete people[id];
  for (const person of found) people[person.id] = person;
  return people;
}

function useStoreValue(myID: string, myEmail?: string) {
  const [data, setData] = useState<Data | null>(null);
  const [problem, setProblem] = useState<string | null>(null);
  const latestLoad = useRef(0);
  const underway = useRef(new Set<string>());
  const commentDrafts = useRef(new Map<string, string>());

  const addPeople = (asked: string[], found: Person[]) =>
    setData((old) => old && { ...old, people: withPeople(old.people, asked, found) });

  const fetchAll = useCallback(async () => {
    const [friendships, requests, blocks, recs] = await Promise.all([
      check(supabase.from("friendships").select("a, b")),
      check(supabase.from("friend_requests").select("from_id, to_id").order("created_at")),
      check(supabase.from("blocks").select("blocked_id")),
      check(supabase.from("recommendations").select(recommendationColumns)
        .order("created_at", { ascending: false })
        .order("created_at", { referencedTable: "comments" })
        .overrideTypes<Recommendation[], { merge: false }>()),
    ]);
    const friendIDs = (friendships ?? []).map((f) => (f.a === myID ? f.b : f.a) as string);
    const incoming = (requests ?? []).filter((r) => r.to_id === myID).map((r) => r.from_id as string);
    const outgoing = (requests ?? []).filter((r) => r.from_id === myID).map((r) => r.to_id as string);
    const blocked = (blocks ?? []).map((b) => b.blocked_id as string);
    const ids = [...new Set([myID, ...friendIDs, ...incoming, ...outgoing, ...blocked, ...(recs ?? []).flatMap((r) => [
      r.author_id, ...r.recipients.map((p) => p.person_id), ...r.reactions.map((p) => p.person_id), ...r.comments.map((c) => c.author_id),
    ])])];
    const people: Person[] = await check(supabase.rpc("people", { ids })) ?? [];
    return { ids, people, friendIDs, incoming, outgoing, blocked, recs: recs ?? [] };
  }, [myID]);

  /// Never throws: a failure is shown as a problem.
  const load = useCallback(async () => {
    const thisLoad = ++latestLoad.current;
    const isLatest = () => thisLoad === latestLoad.current; // Otherwise a newer load is on its way.
    try {
      const { ids, people, ...rest } = await fetchAll();
      if (!isLatest()) return;
      if (!people.some((person) => person.id === myID)) { // The account was deleted on another device.
        await signOut();
        return;
      }
      setData((old) => ({ ...rest, people: withPeople(old?.people, ids, people) }));
      setProblem((old) => (old === loadProblem ? null : old)); // Leaves up what a failed change said.
    } catch {
      if (isLatest()) setProblem(loadProblem);
    }
  }, [fetchAll, myID]);

  useEffect(() => {
    const refresh = () => { if (!document.hidden) load(); };
    refresh();
    document.addEventListener("visibilitychange", refresh);
    return () => document.removeEventListener("visibilitychange", refresh);
  }, [load]);

  return useMemo(() => {
    /// Makes a change, then reloads so the page shows what the database has. False if it failed.
    /// A second tap on the same thing (the same `key`) is ignored until the first is done.
    async function change(key: string, request: PromiseLike<{ data: unknown; error: { message: string } | null }>) {
      if (underway.current.has(key)) return false; // The request is only sent once awaited.
      underway.current.add(key);
      setProblem(null);
      try {
        await check(request);
        await load();
        return true;
      } catch {
        setProblem("That didn't work. Try again.");
        load();
        return false;
      } finally {
        underway.current.delete(key);
      }
    }

    const recs = data?.recs ?? [];
    const isArchived = (rec: Recommendation) => rec.archives.length > 0;
    const fromOthers = recs.filter((r) => r.author_id !== myID);
    const people = (ids: string[]) => ids.flatMap((id) => data?.people[id] ?? []).sort((a, b) => a.name.localeCompare(b.name));
    const pair = (id: string) => (id < myID ? { a: id, b: myID } : { a: myID, b: id });

    return {
      myID,
      /// From your sign-in. Nobody else can look it up.
      myEmail,
      isLoaded: data !== null,
      problem,
      clearProblem: () => setProblem(null),
      load,

      // People
      me: data?.people[myID],
      person: (id: string) => data?.people[id],
      people,
      addPeople,
      friendIDs: data?.friendIDs ?? [],
      friends: people(data?.friendIDs ?? []),
      incoming: data?.incoming ?? [],
      outgoing: data?.outgoing ?? [],
      blocked: people(data?.blocked ?? []),
      isBlocked: (id: string) => data?.blocked.includes(id) ?? false,
      isFriend: (id: string) => data?.friendIDs.includes(id) ?? false,
      requestFriend: (id: string) => change(`person ${id}`, supabase.rpc("request_friend", { person: id })),
      acceptFriend: (id: string) => change(`person ${id}`, supabase.rpc("accept_friend", { person: id })),
      declineRequest: (id: string) => change(`person ${id}`, supabase.from("friend_requests").delete().match({ from_id: id, to_id: myID })),
      cancelRequest: (id: string) => change(`person ${id}`, supabase.from("friend_requests").delete().match({ from_id: myID, to_id: id })),
      removeFriend: (id: string) => change(`person ${id}`, supabase.from("friendships").delete().match(pair(id))),
      /// Also ends the friendship and any request.
      block: (id: string) => change(`person ${id}`, supabase.rpc("block_person", { person: id })),
      unblock: (id: string) => change(`person ${id}`, supabase.from("blocks").delete().match({ blocker_id: myID, blocked_id: id })),
      setShowsFriends: (value: boolean) => change("shows friends", supabase.from("profiles").update({ shows_friends: value }).eq("id", myID)),

      // Recommendations
      rec: (id: string) => recs.find((r) => r.id === id),
      forMe: fromOthers.filter((r) => !isArchived(r)),
      archived: fromOthers.filter(isArchived),
      mine: recs.filter((r) => r.author_id === myID),
      from: (id: string) => recs.filter((r) => r.author_id === id),
      /// Which of yours a friend can see.
      visibleTo: (id: string) => recs.filter((r) =>
        r.author_id === myID && (r.all_friends || r.recipients.some((p) => p.person_id === id))),
      isArchived,
      toggleArchived: (rec: Recommendation) => change(`archive ${rec.id}`, isArchived(rec)
        ? supabase.from("archives").delete().match({ rec_id: rec.id, person_id: myID })
        : supabase.from("archives").insert({ rec_id: rec.id })),
      save: (id: string | null, draft: Draft) => change(`save ${id}`, supabase.rpc("save_recommendation", { rec: id, ...draft })),
      remove: (rec: Recommendation) => change(`remove ${rec.id}`, supabase.from("recommendations").delete().eq("id", rec.id)),

      // Reactions and comments
      /// Half-written comments, by recommendation, kept while you look at other pages.
      commentDrafts: commentDrafts.current,
      toggleReaction: (rec: Recommendation, kind: Reaction) =>
        change(`${kind} ${rec.id}`, rec.reactions.some((r) => r.person_id === myID && r.kind === kind)
          ? supabase.from("reactions").delete().match({ rec_id: rec.id, person_id: myID, kind })
          : supabase.from("reactions").insert({ rec_id: rec.id, kind })),
      addComment: (rec: Recommendation, body: string) =>
        change(`comment ${rec.id}`, supabase.from("comments").insert({ rec_id: rec.id, body: body.trim() })),
      canDelete: (comment: Comment, rec: Recommendation) => comment.author_id === myID || rec.author_id === myID,
      removeComment: (comment: Comment) => change(`remove ${comment.id}`, supabase.from("comments").delete().eq("id", comment.id)),
    };
  }, [data, problem, load, myID, myEmail]);
}

const StoreContext = createContext<ReturnType<typeof useStoreValue> | null>(null);

export function StoreProvider({ myID, myEmail, children }: { myID: string; myEmail?: string; children: ReactNode }) {
  return <StoreContext value={useStoreValue(myID, myEmail)}>{children}</StoreContext>;
}

export const useStore = () => useContext(StoreContext)!;
