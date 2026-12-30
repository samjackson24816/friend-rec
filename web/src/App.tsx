import type { Session } from "@supabase/supabase-js";
import { Archive, CircleUserRound, Inbox, Plus } from "lucide-react";
import { createContext, useContext, useEffect, useRef, useState } from "react";
import { createBrowserRouter, Link, NavLink, Outlet, ScrollRestoration, useMatch, useNavigate } from "react-router";
import { RouterProvider } from "react-router/dom";
import { supabase, type Recommendation } from "./api";
import { AddPage, Compose, type Draft } from "./Compose";
import { AddFriend, BlockedPage, FriendsPage, PersonPage, RequestsPage } from "./Friends";
import { HomeScreenSteps, shouldOfferHomeScreen } from "./HomeScreen";
import { ProfilePage } from "./Profile";
import { forgetBrowser, onNotificationTap, syncBrowser } from "./push";
import { RecommendationPage, RecommendationRow } from "./Recommendations";
import { ChooseUsername, hasChosenUsername, SignIn } from "./SignIn";
import { StoreProvider, useStore } from "./store";
import { Empty, Page, Problem, Section } from "./ui";

/// Opens the form to edit one of your recommendations.
const EditContext = createContext<(rec: Recommendation) => void>(() => {});
export const useEdit = () => useContext(EditContext);

const router = createBrowserRouter([{
  element: <Layout />,
  children: [
    { path: "/", element: <ForYouPage /> },
    { path: "/add", element: <AddPage /> },
    { path: "/archived", element: <ArchivedPage /> },
    { path: "/recs/:id", element: <RecommendationPage /> },
    { path: "/profile", element: <ProfilePage /> },
    { path: "/friends", element: <FriendsPage /> },
    { path: "/requests", element: <RequestsPage key="incoming" kind="incoming" /> },
    { path: "/requests/sent", element: <RequestsPage key="outgoing" kind="outgoing" /> },
    { path: "/blocked", element: <BlockedPage /> },
    { path: "/people/:id", element: <PersonPage /> },
    { path: "*", element: <Page title="Not Found" back><Empty title="Page Not Found" /></Page> },
  ],
}]);

export function App() {
  const [session, setSession] = useState<Session | null>();
  useEffect(() => {
    const { data } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === "SIGNED_OUT") {
        router.navigate("/"); // So the next person starts on Recs For You.
        forgetBrowser(); // Also covers being signed out without asking, such as on another tab.
      }
      setSession(session);
    });
    return () => data.subscription.unsubscribe();
  }, []);

  const userID = session?.user.id;
  useEffect(() => { if (userID) syncBrowser(userID); }, [userID]);

  if (session === undefined) return null;
  if (!session) return <SignIn />;
  if (!hasChosenUsername(session.user)) return <ChooseUsername key={session.user.id} user={session.user} />;
  const myID = session.user.id;
  return <StoreProvider key={myID} myID={myID} myEmail={session.user.email}><RouterProvider router={router} /></StoreProvider>;
}

function Layout() {
  const store = useStore();
  const isReading = useMatch("/recs/:id");
  const [editing, setEditing] = useState<Recommendation | null>(null);
  const [isOffering, setOffering] = useState(shouldOfferHomeScreen);
  const stopEditing = () => setEditing(null);
  const draft = useRef<Draft | null>(null);

  const navigate = useNavigate();
  const { load } = store;
  // Loads first, since what the notification is about is usually new.
  useEffect(() => onNotificationTap(async (path) => { await load(); navigate(path); }), [load, navigate]);

  return (
    <EditContext value={setEditing}>
      <Problem />
      {store.isLoaded && store.me && <Outlet context={draft} />}
      {/* The comment box takes this spot on a recommendation's own page. */}
      {!isReading && (
        <nav className="tabs">
          <NavLink to="/"><Inbox aria-hidden /> Recs For You</NavLink>
          <NavLink to="/add"><Plus aria-hidden /> Add</NavLink>
          <NavLink to="/profile">
            <span className="badged"><CircleUserRound aria-hidden />{store.incoming.length > 0 && (
              <span className="badge" aria-label={`${store.incoming.length} friend requests`}>{store.incoming.length}</span>
            )}</span> Profile
          </NavLink>
        </nav>
      )}
      {editing && <Compose editing={editing} onClose={stopEditing} onSaved={stopEditing} />}
      {store.isLoaded && store.me && isOffering && <HomeScreenSteps isOffer onClose={() => setOffering(false)} />}
      <ScrollRestoration />
    </EditContext>
  );
}

function ForYouPage() {
  const store = useStore();
  const [isAdding, setAdding] = useState(false);
  return (
    <Page title="Recs For You"
      left={<Link to="/archived" aria-label="Archived"><Archive aria-hidden /></Link>}
      right={<Link to="/add" aria-label="New Recommendation"><Plus aria-hidden /></Link>}>
      {store.forMe.length > 0
        ? <Section>{store.forMe.map((rec) => <RecommendationRow key={rec.id} rec={rec} />)}</Section>
        : store.friends.length === 0
          ? <Empty title="Add Your Friends"
              action={<button className="pill filled" onClick={() => setAdding(true)}>Find People</button>}>
              Their recommendations show up here once they accept.
            </Empty>
          : <Empty title={store.archived.length ? "No New Recommendations" : "No Recommendations Yet"}>
              Recommendations for you show up here.
            </Empty>}
      {isAdding && <AddFriend onClose={() => setAdding(false)} />}
    </Page>
  );
}

function ArchivedPage() {
  const store = useStore();
  return (
    <Page title="Archived" back>
      {store.archived.length === 0
        ? <Empty title="Nothing Archived">Use the ••• menu on a recommendation to archive it.</Empty>
        : <Section>{store.archived.map((rec) => <RecommendationRow key={rec.id} rec={rec} />)}</Section>}
    </Page>
  );
}
