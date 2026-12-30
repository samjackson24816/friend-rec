import { check, supabase } from "./api";

/// Notifications in this browser. The background half is public/sw.js.
/// Notifications are off everywhere until this key is set up. See the README.
const publicKey: string | undefined = import.meta.env.VITE_VAPID_PUBLIC_KEY;
export const pushIsSetUp = !!publicKey;
export const canPush = "serviceWorker" in navigator && "PushManager" in window && "Notification" in window;

/// Remembers who turned notifications on in this browser, so they never go to the next person.
const ownerKey = "notifications-for";

const currentSubscription = async () =>
  canPush ? (await navigator.serviceWorker.getRegistration())?.pushManager.getSubscription() : null;

/// Call it straight from a tap: browsers only ask for permission then. False if it wasn't given.
export async function turnOn(myID: string) {
  if (await Notification.requestPermission() !== "granted") return false;
  await register();
  localStorage.setItem(ownerKey, myID);
  return true;
}

async function register() {
  await navigator.serviceWorker.register("/sw.js");
  const { pushManager } = await navigator.serviceWorker.ready;
  const options = { userVisibleOnly: true, applicationServerKey: publicKey };
  const subscription = await pushManager.subscribe(options).catch(async () => {
    // Fails if the site's key changed. Start over.
    await (await pushManager.getSubscription())?.unsubscribe();
    return pushManager.subscribe(options);
  });
  const { endpoint, keys } = subscription.toJSON();
  await check(supabase.rpc("register_push_device", { endpoint, p256dh: keys?.p256dh, auth: keys?.auth }));
}

/// Run when someone is signed in. Renews their notifications here, since browsers sometimes replace
/// the address they're sent to, or stops the ones for whoever used this browser before.
/// Returns whether this person has notifications on here.
export async function syncBrowser(myID: string) {
  if (!pushIsSetUp || !canPush) return false;
  if (localStorage.getItem(ownerKey) !== myID || Notification.permission !== "granted") {
    await forgetBrowser();
    return false;
  }
  await register().catch(() => {}); // Probably offline. The last address still stands.
  return !!await currentSubscription();
}

/// Stops notifications in this browser, even if the server can't be reached.
export async function forgetBrowser() {
  localStorage.removeItem(ownerKey);
  await (await currentSubscription())?.unsubscribe().catch(() => {});
}

/// Stops them and tells the server, which has to happen while still signed in.
export async function turnOff() {
  const subscription = await currentSubscription();
  await forgetBrowser(); // First, so it works offline too. The server finds out when it next sends.
  if (subscription) await supabase.from("push_devices").delete().eq("endpoint", subscription.endpoint);
}

/// Signs out of this browser only.
export async function signOut() {
  await Promise.race([turnOff().catch(() => {}), new Promise((resolve) => setTimeout(resolve, 3000))]); // Don't get stuck.
  await supabase.auth.signOut({ scope: "local" }); // App then shows the sign-in page.
}

/// Calls back with the page to open when a notification is tapped while the site is already open.
/// If a form is open over the page, waits until it's closed, so nothing typed is lost.
export function onNotificationTap(open: (path: string) => void) {
  if (!canPush) return;
  const openWhenFree = (path: string) => {
    const form = document.querySelector("dialog[open]");
    if (form) form.addEventListener("close", () => openWhenFree(path), { once: true });
    else open(path);
  };
  const onMessage = (event: MessageEvent) => { if (event.data?.open) openWhenFree(event.data.open); };
  navigator.serviceWorker.addEventListener("message", onMessage);
  return () => navigator.serviceWorker.removeEventListener("message", onMessage);
}
