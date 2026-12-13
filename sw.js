"use strict";

self.addEventListener("push", (event) => {
  let payload = {};
  try {
    payload = event.data ? event.data.json() : {};
  } catch (_) {
    payload = { body: event.data ? event.data.text() : "" };
  }

  const title = payload.title || "CreatorVerse";
  const options = {
    body: payload.body || "You have a new update from CreatorVerse.",
    icon: "/assets/creatorverse-brand.svg",
    badge: "/assets/creatorverse-brand.svg",
    tag: payload.type === "morning_reminder"
      ? "creatorverse-morning-reminder"
      : (payload.notification_id || "creatorverse-update"),
    renotify: false,
    data: {
      href: payload.href || "/notifications.html",
      notification_id: payload.notification_id || null
    }
  };

  event.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener("notificationclick", (event) => {
  event.notification.close();
  const requested = event.notification.data && event.notification.data.href
    ? event.notification.data.href
    : "/notifications.html";

  let target;
  try {
    target = new URL(requested, self.location.origin);
    if (target.origin !== self.location.origin) target = new URL("/notifications.html", self.location.origin);
  } catch (_) {
    target = new URL("/notifications.html", self.location.origin);
  }

  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true });
    for (const client of windows) {
      if ("focus" in client) {
        await client.navigate(target.href);
        return client.focus();
      }
    }
    return self.clients.openWindow(target.href);
  })());
});
