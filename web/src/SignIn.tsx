import { useState } from "react";
import { supabase } from "./api";
import { Section } from "./ui";

export function SignIn() {
  const [problem, setProblem] = useState<string | null>(null);
  const report = ({ error }: { error: { message: string } | null }) => { if (error) setProblem("Couldn't sign in. Try again."); };
  return (
    <main className="signin">
      <h1>Friend Rec</h1>
      <p className="muted">Recommend movies, books, podcasts and more to your friends, and choose who sees each one.</p>
      {problem && <p className="error" role="alert">{problem}</p>}
      {import.meta.env.DEV
        ? <TestAccounts onResult={report} />
        : <button className="big" onClick={() => supabase.auth.signInWithOAuth({
            provider: "google", options: { redirectTo: window.location.origin },
          }).then(report)}>Continue with Google</button>}
      <p className="privacy"><a href="/privacy">Privacy</a></p>
    </main>
  );
}

/// The made-up people from supabase/seed.sql. Left out of the real site.
function TestAccounts({ onResult }: { onResult: (result: { error: { message: string } | null }) => void }) {
  const accounts = [["sam", "Sam Test"], ["maya", "Maya Torres"], ["leop", "Leo Park"], ["priyan", "Priya Nair"],
    ["jonah", "Jonah Reed"], ["elisem", "Elise Martin"]] as const;
  return (
    <Section title="Test accounts" footer="Only on this computer. The real site will use Google.">
      {accounts.map(([username, name]) => (
        <button key={username} className="row action" onClick={() => supabase.auth
          .signInWithPassword({ email: `${username}@example.test`, password: "local-test-only" }).then(onResult)}>{name}</button>
      ))}
    </Section>
  );
}
