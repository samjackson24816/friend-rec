import { useEffect, useState } from "react";
import { check, supabase } from "./api";
import { canAddToHomeScreen } from "./HomeScreen";
import { canPush, pushIsSetUp, syncBrowser, turnOff, turnOn } from "./push";
import { useStore } from "./store";
import { Section } from "./ui";

/// The database uses the same names.
const kinds = [
  ["request", "Friend Requests"],
  ["accept", "Accepted Requests"],
  ["comment", "Comments"],
  ["recommendation", "New Recommendations"],
] as const;

/// The Notifications section on Profile.
export function NotificationSettings({ onShowSteps }: { onShowSteps: () => void }) {
  if (!pushIsSetUp) return null;
  if (canAddToHomeScreen()) {
    return (
      <Section title="Notifications" footer="On iPhones and iPads, notifications only work when Friend Rec is opened from the Home Screen. Add it there first, then turn them on here.">
        <button className="row action" onClick={onShowSteps}>Set Up Notifications</button>
      </Section>
    );
  }
  if (!canPush) {
    return (
      <Section title="Notifications" footer="iPhones and iPads need iOS 16.4 or later.">
        <p className="row muted">This browser can't show notifications.</p>
      </Section>
    );
  }
  return <Switches />;
}

function Switches() {
  const { myID } = useStore();
  /// Undefined until it's known.
  const [isOn, setOn] = useState<boolean>();
  /// Kinds that are turned off. Undefined until loaded.
  const [off, setOff] = useState<string[]>();
  const [isBusy, setBusy] = useState(false);
  const [problem, setProblem] = useState<string | null>(null);
  const isBlocked = Notification.permission === "denied";

  useEffect(() => {
    let isCurrent = true;
    syncBrowser(myID).then((on) => { if (isCurrent) setOn(on); }, () => { if (isCurrent) setOn(false); });
    return () => { isCurrent = false; };
  }, [myID]);

  useEffect(() => {
    if (!isOn) return;
    let isCurrent = true;
    check(supabase.from("notifications_off").select("kind")).then(
      (rows) => { if (isCurrent) setOff((rows ?? []).map((row) => row.kind as string)); },
      () => { if (isCurrent) setProblem("Couldn't load your choices. Check your connection."); });
    return () => { isCurrent = false; };
  }, [isOn]);

  /// One change at a time. Says so if it fails.
  async function change(action: () => Promise<void>) {
    if (isBusy) return;
    setBusy(true);
    setProblem(null);
    try { await action(); } catch { setProblem("That didn't work. Try again."); }
    setBusy(false);
  }

  const setDevice = (on: boolean) => change(async () => {
    if (on) setOn(await turnOn(myID)); // Nothing may come before this, or the browser won't ask.
    else { await turnOff(); setOn(false); }
  });

  const setKind = (kind: string, on: boolean) => change(async () => {
    const table = supabase.from("notifications_off");
    await check(on ? table.delete().eq("kind", kind) : table.upsert({ kind }, { ignoreDuplicates: true }));
    setOff((old = []) => on ? old.filter((k) => k !== kind) : [...old, kind]);
  });

  return (
    <Section title="Notifications" footer={problem ? <span className="destructive" role="alert">{problem}</span>
      : isBlocked ? "Notifications are blocked. Allow them for Friend Rec in your browser or phone settings, then come back."
      : isOn ? "Turning off one kind turns it off on all your devices."
      : "Hear about friend requests, comments and new recommendations, even when Friend Rec is closed."}>
      <label className="row spread">Notifications on This Device
        <input type="checkbox" role="switch" className="switch" checked={isOn ?? false}
          disabled={isBlocked || isOn === undefined} onChange={(e) => setDevice(e.target.checked)} />
      </label>
      {isOn && off && kinds.map(([kind, label]) => (
        <label key={kind} className="row spread">{label}
          <input type="checkbox" role="switch" className="switch" checked={!off.includes(kind)}
            onChange={(e) => setKind(kind, e.target.checked)} />
        </label>
      ))}
    </Section>
  );
}
