(function () {
  "use strict";

  var VAPID_PUBLIC_KEY = "BKl1aPXuDKOJiBCWSk8-rP1TI0r4KP7QwLwXN7F4JHl1LzzvwXYfMQ76mZYYJ71UMg0jtyQw8cEDmBTG_BOKFnw";
  var initialized = false;

  function buttons() {
    return [
      document.getElementById("cv-enable-browser-push"),
      document.getElementById("cv-enable-browser-push-page")
    ].filter(Boolean);
  }

  function setButtonText(text, disabled) {
    buttons().forEach(function (button) {
      button.textContent = text;
      button.disabled = !!disabled;
    });
  }

  function status(message, good) {
    var node = document.getElementById("cv-browser-push-status");
    if (!node) {
      node = document.createElement("p");
      node.id = "cv-browser-push-status";
      node.setAttribute("role", "status");
      node.style.cssText = "margin:8px 0 0;font-size:12px;line-height:1.5;color:var(--text-secondary,#9aaba5)";
      var pageButton = document.getElementById("cv-enable-browser-push-page");
      if (pageButton && pageButton.parentNode) pageButton.parentNode.appendChild(node);
      else {
        var panelButton = document.getElementById("cv-enable-browser-push");
        if (panelButton && panelButton.parentNode) panelButton.parentNode.appendChild(node);
      }
    }
    node.textContent = message;
    node.style.color = good ? "var(--success,#16875d)" : "var(--text-secondary,#9aaba5)";
  }

  function decodeKey(value) {
    var padding = "=".repeat((4 - value.length % 4) % 4);
    var base64 = (value + padding).replace(/-/g, "+").replace(/_/g, "/");
    var raw = atob(base64);
    var output = new Uint8Array(raw.length);
    for (var i = 0; i < raw.length; i++) output[i] = raw.charCodeAt(i);
    return output;
  }

  async function refreshState() {
    var sb = window.CV_SB;
    if (!sb) return;
    var result = await sb.auth.getUser();
    var user = result.data && result.data.user;
    if (!user) {
      setButtonText("Sign in to enable notifications", true);
      return;
    }
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
      setButtonText("Browser push not supported", true);
      return;
    }
    if (Notification.permission === "denied") {
      setButtonText("Notifications blocked in browser settings", true);
      return;
    }
    if (Notification.permission === "granted") {
      var registration = await navigator.serviceWorker.getRegistration("/");
      var subscription = registration && await registration.pushManager.getSubscription();
      if (subscription) {
        setButtonText("Browser notifications enabled", true);
        return;
      }
    }
    setButtonText("Enable browser notifications", false);
  }

  async function enable() {
    var sb = window.CV_SB;
    if (!sb) throw new Error("CreatorVerse account services are still loading. Please try again.");
    var auth = await sb.auth.getUser();
    if (auth.error || !auth.data || !auth.data.user) {
      throw new Error("Please sign in to your CreatorVerse account first.");
    }
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
      throw new Error("This browser does not support push notifications. Try an updated Chrome or Edge browser.");
    }

    var permission = Notification.permission;
    if (permission !== "granted") permission = await Notification.requestPermission();
    if (permission !== "granted") {
      throw new Error("Notification permission was not granted. You can enable it in your browser site settings.");
    }

    var registration = await navigator.serviceWorker.register("/sw.js", { scope: "/" });
    await navigator.serviceWorker.ready;
    var subscription = await registration.pushManager.getSubscription();
    if (!subscription) {
      subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: decodeKey(VAPID_PUBLIC_KEY)
      });
    }

    var json = subscription.toJSON();
    if (!json.endpoint || !json.keys || !json.keys.p256dh || !json.keys.auth) {
      throw new Error("The browser did not return a complete push subscription. Please retry.");
    }

    var saved = await sb.rpc("cv_register_web_push_subscription", {
      p_endpoint: json.endpoint,
      p_p256dh: json.keys.p256dh,
      p_auth_key: json.keys.auth,
      p_expiration_time: json.expirationTime ? new Date(json.expirationTime).toISOString() : null,
      p_user_agent: navigator.userAgent
    });
    if (saved.error) throw saved.error;
    status("Browser notifications are enabled for this CreatorVerse account.", true);
    setButtonText("Browser notifications enabled", true);
  }

  function addStyles() {
    if (document.getElementById("cv-browser-push-styles")) return;
    var style = document.createElement("style");
    style.id = "cv-browser-push-styles";
    style.textContent = ".cv-browser-push-button{display:inline-flex;align-items:center;justify-content:center;min-height:40px;padding:9px 14px;border:1px solid var(--border-color,rgba(120,150,135,.35));border-radius:10px;background:var(--accent, #087b55);color:#fff;font:600 12px/1.3 inherit;cursor:pointer}.cv-browser-push-button:disabled{opacity:.68;cursor:default}.cv-morning-push-card{display:flex;align-items:center;justify-content:space-between;gap:18px;flex-wrap:wrap;margin:0 0 22px;padding:16px 18px;border:1px solid var(--border-color,rgba(120,150,135,.3));border-radius:16px;background:var(--surface,rgba(10,40,30,.55))}.cv-morning-push-card strong{display:block;font-size:15px}.cv-morning-push-card p{margin:5px 0 0;color:var(--text-secondary,#9aaba5);font-size:12px;line-height:1.5;max-width:560px}";
    document.head.appendChild(style);
  }

  function init() {
    if (initialized) return;
    initialized = true;
    addStyles();
    buttons().forEach(function (button) {
      button.addEventListener("click", async function () {
        button.disabled = true;
        button.textContent = "Enabling notifications…";
        try {
          await enable();
        } catch (error) {
          status(error && error.message ? error.message : "Could not enable browser notifications.", false);
          setButtonText("Enable browser notifications", false);
        }
      });
    });
    refreshState().catch(function (error) {
      console.warn("CreatorVerse browser push status:", error);
    });
    if (window.CV_SB && window.CV_SB.auth) {
      window.CV_SB.auth.onAuthStateChange(function () {
        refreshState().catch(function (error) { console.warn("CreatorVerse push auth refresh:", error); });
      });
    }
    window.addEventListener("focus", function () {
      refreshState().catch(function (error) { console.warn("CreatorVerse push focus refresh:", error); });
    });
  }

  document.addEventListener("cv-ready", init);
  if (window.CV_SB) init();
  document.addEventListener("DOMContentLoaded", function () {
    if (window.CV_SB) init();
  });
})();
