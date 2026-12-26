import type { User } from "@supabase/supabase-js";
import { useEffect, useState, type FormEvent } from "react";
import { check, cleanUsername, profileError, supabase, usernameProblem } from "./api";
import { finished, isBackFromGoogle, startGoogle } from "./google";
import { Section } from "./ui";

export function SignIn() {
  const [problem, setProblem] = useState<string | null>(null);
  const [isFinishing, setFinishing] = useState(isBackFromGoogle);
  useEffect(() => {
    finished.then((worked) => {
      setFinishing(false);
      if (!worked) setProblem("Couldn't sign in. Try again.");
    });
  }, []);
  const report = ({ error }: { error: { message: string } | null }) => { if (error) setProblem("Couldn't sign in. Try again."); };
  if (isFinishing) return <main className="signin"><p className="muted">Signing in…</p></main>;
  return (
    <main className="signin">
      <h1>Friend Rec</h1>
      <p className="muted">Recommend movies, books, podcasts and more, and choose who sees each one.</p>
      {problem && <p className="error" role="alert">{problem}</p>}
      {import.meta.env.DEV
        ? <TestAccounts onResult={report} />
        : <button className="big" onClick={() => startGoogle().catch(() => setProblem("Couldn't sign in. Try again."))}>Continue with Google</button>}
      <p className="privacy muted">By continuing, you agree to the <a href="/privacy.html">Privacy Policy</a>.</p>
    </main>
  );
}

/// Set on your sign-in once you've picked a username, so you're only asked once.
export const hasChosenUsername = (user: User) => user.user_metadata.chose_username === true;

/// The last step of making an account. Until then you have a made-up username.
export function ChooseUsername({ user }: { user: User }) {
  const [text, setText] = useState("");
  const [problem, setProblem] = useState<string | null>(null);
  const [isSaving, setSaving] = useState(false);
  const username = cleanUsername(text);
  const invalid = usernameProblem(username);

  async function save(event: FormEvent) {
    event.preventDefault();
    if (invalid || isSaving) return;
    setSaving(true);
    setProblem(null);
    try {
      await check(supabase.from("profiles").update({ username }).eq("id", user.id));
      const { error } = await supabase.auth.updateUser({ data: { chose_username: true } }); // App then moves on.
      if (error) throw error;
    } catch (error) {
      setProblem(profileError(error, username));
      setSaving(false);
    }
  }

  return (
    <main className="signin">
      <h1>Pick a Username</h1>
      <p className="muted">People can find you by it. You can change it later.</p>
      <form onSubmit={save}>
        <Section footer={problem || (text && invalid)
          ? <span className="destructive" role="alert">{problem ?? invalid}</span>
          : "3 to 20 letters, numbers, periods or underscores."}>
          <label className="row spread">Username
            <input autoFocus autoComplete="off" autoCapitalize="none" autoCorrect="off" spellCheck={false}
              value={text} onChange={(e) => { setText(e.target.value); setProblem(null); }} />
          </label>
        </Section>
        <button className="big" disabled={!!invalid || isSaving}>Continue</button>
      </form>
      <p className="privacy"><button onClick={() => supabase.auth.signOut({ scope: "local" })}>Sign Out</button></p>
    </main>
  );
}

/// The made-up people from supabase/seed.sql. Left out of the real site.
function TestAccounts({ onResult }: { onResult: (result: { error: { message: string } | null }) => void }) {
  const accounts = [["sam", "Sam Test"], ["maya", "Maya Torres"], ["leop", "Leo Park"], ["priyan", "Priya Nair"],
    ["jonah", "Jonah Reed"], ["elisem", "Elise Martin"], ["new", "New Person"]] as const;
  return (
    <Section title="Test accounts" footer="Only on this computer. The real site will use Google.">
      {accounts.map(([username, name]) => (
        <button key={username} className="row action" onClick={() => supabase.auth
          .signInWithPassword({ email: `${username}@example.test`, password: "local-test-only" }).then(onResult)}>{name}</button>
      ))}
    </Section>
  );
}
