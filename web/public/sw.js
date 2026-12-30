// Runs in the background, even with the site closed, to show notifications and open them.
// It doesn't store pages or make the site work offline.

self.addEventListener("install", () => self.skipWaiting());

self.addEventListener("push", (event) => {
  let message = {};
  try { message = event.data.json(); } catch { /* Still shows something: browsers require it. */ }
  const { title = "Friend Rec", body, tag, path = "/" } = message;
  event.waitUntil(self.registration.showNotification(title, { body, tag, icon: "/icon.png", data: { path } }));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  event.waitUntil(open(event.notification.data.path));
});

/// Uses a window that's already open, if there is one. It is told where to go rather than reloaded,
/// so nothing half-written is lost. See onNotificationTap() in src/push.ts.
async function open(path) {
  const windows = (await self.clients.matchAll({ type: "window", includeUncontrolled: true }))
    .filter((window) => !new URL(window.url).pathname.startsWith("/privacy"));
  const window = windows.find((w) => w.focused) ?? windows.find((w) => w.visibilityState === "visible") ?? windows[0];
  if (!window) return self.clients.openWindow(path);
  await window.focus().catch(() => {});
  window.postMessage({ open: path });
}
