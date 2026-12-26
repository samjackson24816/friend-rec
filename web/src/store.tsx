import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, type ReactNode } from "react";
import {
  check, recommendationColumns, supabase,
  type Comment, type Draft, type Person, type Reaction, type Recommendation,
} from "./api";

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

function useStoreValue(myID: string, myEmail?: string) {
  const [data, setData] = useState<Data | null>(null);
  const [problem, setProblem] = useState<string | null>(null);
  const latestLoad = useRef(0);

  const addPeople = (people: Person[]) => setData((old) => old && {
    ...old, people: { ...old.people, ...Object.fromEntries(people.map((p) => [p.id, p])) },
  });

  const load = useCallback(async () => {
    const thisLoad = ++latestLoad.current;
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
    const ids = new Set([myID, ...friendIDs, ...incoming, ...outgoing, ...blocked, ...(recs ?? []).flatMap((r) => [
      r.author_id, ...r.recipients.map((p) => p.person_id), ...r.reactions.map((p) => p.person_id), ...r.comments.map((c) => c.author_id),
    ])]);
    const people: Person[] = await check(supabase.rpc("people", { ids: [...ids] })) ?? [];
    if (thisLoad !== latestLoad.current) return; // A newer load is on its way.
    setData((old) => ({
      people: { ...old?.people, ...Object.fromEntries(people.map((p) => [p.id, p])) },
      friendIDs, incoming, outgoing, blocked, recs: recs ?? [],
    }));
    setProblem(null);
  }, [myID]);

  useEffect(() => {
    const refresh = () => {
      if (!document.hidden) load().catch(() => setProblem("Couldn't load. Check your connection."));
    };
    refresh();
    document.addEventListener("visibilitychange", refresh);
    return () => document.removeEventListener("visibilitychange", refresh);
  }, [load]);

  return useMemo(() => {
    /// Makes a change, then reloads so the page shows what the database has. False if it failed.
    async function change(request: PromiseLike<{ data: unknown; error: { message: string } | null }>) {
      try {
        await check(request);
      } catch {
        setProblem("That didn't work. Try again.");
        load().catch(() => {});
        return false;
      }
      await load().catch(() => setProblem("Couldn't load. Check your connection."));
      return true;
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
      requestFriend: (id: string) => change(supabase.rpc("request_friend", { person: id })),
      acceptFriend: (id: string) => change(supabase.rpc("accept_friend", { person: id })),
      declineRequest: (id: string) => change(supabase.from("friend_requests").delete().match({ from_id: id, to_id: myID })),
      cancelRequest: (id: string) => change(supabase.from("friend_requests").delete().match({ from_id: myID, to_id: id })),
      removeFriend: (id: string) => change(supabase.from("friendships").delete().match(pair(id))),
      /// Also ends the friendship and any request.
      block: (id: string) => change(supabase.rpc("block_person", { person: id })),
      unblock: (id: string) => change(supabase.from("blocks").delete().match({ blocker_id: myID, blocked_id: id })),
      setShowsFriends: (value: boolean) => change(supabase.from("profiles").update({ shows_friends: value }).eq("id", myID)),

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
      toggleArchived: (rec: Recommendation) => change(isArchived(rec)
        ? supabase.from("archives").delete().match({ rec_id: rec.id, person_id: myID })
        : supabase.from("archives").insert({ rec_id: rec.id })),
      save: (id: string | null, draft: Draft) => change(supabase.rpc("save_recommendation", { rec: id, ...draft })),
      remove: (rec: Recommendation) => change(supabase.from("recommendations").delete().eq("id", rec.id)),

      // Reactions and comments
      toggleReaction: (rec: Recommendation, kind: Reaction) =>
        change(rec.reactions.some((r) => r.person_id === myID && r.kind === kind)
          ? supabase.from("reactions").delete().match({ rec_id: rec.id, person_id: myID, kind })
          : supabase.from("reactions").insert({ rec_id: rec.id, kind })),
      addComment: (rec: Recommendation, body: string) =>
        change(supabase.from("comments").insert({ rec_id: rec.id, body: body.trim() })),
      canDelete: (comment: Comment, rec: Recommendation) => comment.author_id === myID || rec.author_id === myID,
      removeComment: (comment: Comment) => change(supabase.from("comments").delete().eq("id", comment.id)),
    };
  }, [data, problem, load, myID, myEmail]);
}

const StoreContext = createContext<ReturnType<typeof useStoreValue> | null>(null);

export function StoreProvider({ myID, myEmail, children }: { myID: string; myEmail?: string; children: ReactNode }) {
  return <StoreContext value={useStoreValue(myID, myEmail)}>{children}</StoreContext>;
}

export const useStore = () => useContext(StoreContext)!;
