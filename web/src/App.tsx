import type { Session } from "@supabase/supabase-js";
import { Archive, CircleUserRound, Inbox, Plus } from "lucide-react";
import { createContext, useContext, useEffect, useState } from "react";
import { createBrowserRouter, Link, NavLink, Outlet, ScrollRestoration, useMatch, useNavigate } from "react-router";
import { RouterProvider } from "react-router/dom";
import { supabase, type Recommendation } from "./api";
import { Compose } from "./Compose";
import { FriendsPage, PersonPage } from "./Friends";
import { ProfilePage } from "./Profile";
import { RecommendationPage, RecommendationRow } from "./Recommendations";
import { SignIn } from "./SignIn";
import { StoreProvider, useStore } from "./store";
import { Empty, Page, Section } from "./ui";

/// Opens the form: for a new recommendation, or to edit the one given.
const ComposeContext = createContext<(rec?: Recommendation) => void>(() => {});
export const useCompose = () => useContext(ComposeContext);

const router = createBrowserRouter([{
  element: <Layout />,
  children: [
    { path: "/", element: <ForYouPage /> },
    { path: "/archived", element: <ArchivedPage /> },
    { path: "/recs/:id", element: <RecommendationPage /> },
    { path: "/profile", element: <ProfilePage /> },
    { path: "/friends", element: <FriendsPage /> },
    { path: "/people/:id", element: <PersonPage /> },
    { path: "*", element: <Page title="Not Found" back><Empty title="Page Not Found" /></Page> },
  ],
}]);

export function App() {
  const [session, setSession] = useState<Session | null>();
  useEffect(() => {
    const { data } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === "SIGNED_OUT") router.navigate("/"); // So the next person starts on For You.
      setSession(session);
    });
    return () => data.subscription.unsubscribe();
  }, []);

  if (session === undefined) return null;
  if (!session) return <SignIn />;
  const myID = session.user.id;
  return <StoreProvider key={myID} myID={myID}><RouterProvider router={router} /></StoreProvider>;
}

function Layout() {
  const store = useStore();
  const navigate = useNavigate();
  const isReading = useMatch("/recs/:id");
  const [composing, setComposing] = useState<{ rec?: Recommendation } | null>(null);
  const compose = (rec?: Recommendation) => setComposing({ rec });

  return (
    <ComposeContext value={compose}>
      {store.problem && (
        <p className="problem" role="alert">{store.problem} <button onClick={() => {
          store.clearProblem();
          store.load().catch(() => {});
        }}>OK</button></p>
      )}
      {store.isLoaded && store.me && <Outlet />}
      {/* The comment box takes this spot on a recommendation's own page. */}
      {!isReading && (
        <nav className="tabs">
          <NavLink to="/"><Inbox aria-hidden /> For You</NavLink>
          <button onClick={() => compose()} disabled={!store.isLoaded}><Plus aria-hidden /> Add</button>
          <NavLink to="/profile">
            <span className="badged"><CircleUserRound aria-hidden />{store.incoming.length > 0 && (
              <span className="badge" aria-label={`${store.incoming.length} friend requests`}>{store.incoming.length}</span>
            )}</span> Profile
          </NavLink>
        </nav>
      )}
      {composing && <Compose editing={composing.rec} onClose={() => setComposing(null)}
        onPost={() => { navigate("/"); window.scrollTo(0, 0); }} />}
      <ScrollRestoration />
    </ComposeContext>
  );
}

function ForYouPage() {
  const store = useStore();
  const compose = useCompose();
  return (
    <Page title="For You"
      left={<Link to="/archived" aria-label="Archived"><Archive aria-hidden /></Link>}
      right={<button aria-label="New Recommendation" onClick={() => compose()}><Plus aria-hidden /></button>}>
      {store.forMe.length === 0
        ? <Empty title={store.archived.length ? "No New Recommendations" : "No Recommendations Yet"}>
            Recommendations from your friends show up here.
          </Empty>
        : <Section>{store.forMe.map((rec) => <RecommendationRow key={rec.id} rec={rec} />)}</Section>}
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
