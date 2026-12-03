// SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
//
// SPDX-License-Identifier: Apache-2.0

// THE HOOKS BOTH SIDES MOUNT. A flash notice dismisses itself wherever it appears, a
// copy-to-clipboard button is a copy-to-clipboard button, and a captcha is asked on the sign-in pages
// and tried on the settings page. Everything else belongs to exactly one audience — see
// `site_hooks.js`, and the admin's hooks `app.js` imports from `mishka_cms_core` and
// `mishka_cms_builder`.

// A NOTICE THAT WAITS TO BE CLICKED IS A NOTICE SITTING OVER THE THING YOU WERE ABOUT TO CLICK, and
// in the editor that is most of the screen — the Review sheet's own header, the top bar's buttons.
// It leaves on its own now, by the same route the click takes, so dismissing early and waiting it
// out end identically.
//
// Client-side because that is all it is: a timer. The server has nothing to decide here, and one
// `Process.send_after` per flash would be a message per notice for something CSS and `setTimeout`
// already do.
const FlashAutoDismiss = {
  mounted() {
    // A notice being read stays: the clock stops while the pointer is on it and starts again,
    // from the full time, when the pointer leaves.
    this.onEnter = () => {
      this.hovered = true;
      clearTimeout(this.timer);
    };
    this.onLeave = () => {
      this.hovered = false;
      this.arm();
    };
    this.el.addEventListener("mouseenter", this.onEnter);
    this.el.addEventListener("mouseleave", this.onLeave);
    this.arm();
  },
  updated() {
    // A second notice reuses this element, so its clock starts again. A patch that leaves the same
    // words keeps the clock running: the page patches often (a preview's dots, a save), and each
    // patch restarting it kept an error on screen for minutes.
    if (this.el.textContent === this.shown) return;
    this.el.style.opacity = "";
    if (!this.hovered) this.arm();
  },
  arm() {
    clearTimeout(this.timer);
    this.shown = this.el.textContent;
    const after = parseInt(this.el.dataset.dismissAfter, 10);
    if (!after) return;
    this.timer = setTimeout(() => {
      this.el.style.transition = "opacity .2s ease";
      this.el.style.opacity = "0";
      setTimeout(() => this.pushEvent("lv:clear-flash", { key: this.el.dataset.kind }), 200);
    }, after);
  },
  destroyed() {
    clearTimeout(this.timer);
    this.el.removeEventListener("mouseenter", this.onEnter);
    this.el.removeEventListener("mouseleave", this.onLeave);
  },
};

// COPY THE ELEMENT'S `data-copy` TO THE CLIPBOARD, then mark the element `data-copied` for a moment.
// The hook never writes into the element: a button LiveView draws is LiveView's, and text swapped in
// over its children fought the next render, so the button jumped in size and lost its icon. The
// caller shows the copied state itself, with Tailwind's `data-[copied]:` or `group-data-[copied]:`
// variants, at the size it already has.
//
// The attribute goes through `this.js()`, so a render that lands inside the moment keeps it. A copy
// the browser refuses (no permission, no secure context) leaves the element as it was.
const COPIED_FOR = 1200;

const CopyToClipboard = {
  mounted() {
    this.onClick = () => {
      const text = this.el.getAttribute("data-copy") || "";
      navigator.clipboard.writeText(text).then(
        () => this.copied(),
        () => {},
      );
    };
    this.el.addEventListener("click", this.onClick);
  },
  copied() {
    clearTimeout(this.timer);
    this.js().setAttribute(this.el, "data-copied", "");
    this.timer = setTimeout(() => this.js().removeAttribute(this.el, "data-copied"), COPIED_FOR);
  },
  destroyed() {
    clearTimeout(this.timer);
    this.el.removeEventListener("click", this.onClick);
  },
};

// ONE HOOK FOR EVERY CAPTCHA PROVIDER. `MishkaCmsCore.Captcha.Widget` draws a box with the provider's
// script, the global it defines, how to draw it and its options, so a provider an extension adds
// needs no script of its own when its browser API is the one Turnstile, reCAPTCHA and hCaptcha
// share: `render(element, options)` with a `callback` handing back the token, `reset(widget)`, and
// for a score `execute(sitekey, {action})`.
//
// Both sides mount it: the sign-in pages load the site bundle, or the app's own while their site is
// offline, and the settings page tries a provider's keys.
//
// A provider's script is loaded once per address, by `onload=` callback — both providers call it
// once their API can be used. A script element added from here is allowed by its origin, which the
// security headers name on the sites that use the provider.
const captchaScripts = {};
let captchaLoads = 0;

function loadCaptcha(src, global) {
  if (!captchaScripts[src]) {
    const callback = `mishkaCaptchaLoaded${captchaLoads++}`;

    captchaScripts[src] = new Promise((resolve, reject) => {
      window[callback] = () => resolve(window[global]);

      const script = document.createElement("script");
      script.src = `${src}${src.includes("?") ? "&" : "?"}onload=${callback}`;
      script.async = true;
      script.onerror = () => {
        delete captchaScripts[src];
        reject(new Error(`could not load ${src}`));
      };
      document.head.appendChild(script);
    });
  }

  return captchaScripts[src];
}

// THE TOKEN GOES IN THE BOX'S HIDDEN INPUT, the form's `captcha_token` field, and is good for one
// check: a refused submit is answered with `mishka:captcha:reset`, which empties it and asks the
// provider for a fresh one. A widget's token comes back through its `callback`; a score's is asked
// for as the form is sent — the submit is held back until it arrives, then sent again with it.
const Captcha = {
  mounted() {
    this.input = this.el.querySelector("[data-captcha-token]");
    this.box = this.el.querySelector("[data-captcha-box]");
    this.form = this.el.closest("form");
    this.options = JSON.parse(this.el.dataset.options || "{}");
    this.handleEvent("mishka:captcha:reset", () => this.reset());

    loadCaptcha(this.el.dataset.script, this.el.dataset.global)
      .then((api) => {
        if (!this.el.isConnected) return;

        this.api = api;

        if (this.el.dataset.mode === "score") this.holdSubmit();
        else this.draw();
      })
      .catch(() => {});
  },

  draw() {
    this.widget = this.api.render(this.box, {
      ...this.options,
      callback: (token) => (this.input.value = token),
      "expired-callback": () => (this.input.value = ""),
      "error-callback": () => (this.input.value = ""),
    });
  },

  // On the form itself, so it runs before LiveView's listener on the window and can stop it. A score
  // the provider could not give lets the submit through once without a token, so the page says why
  // rather than doing nothing.
  holdSubmit() {
    this.onSubmit = (event) => {
      if (this.input.value || this.sendBare) {
        this.sendBare = false;
        return;
      }

      event.preventDefault();
      event.stopImmediatePropagation();

      const send = (token) => {
        this.input.value = token || "";
        this.sendBare = !token;
        this.form.requestSubmit();
      };

      this.api.ready(() =>
        Promise.resolve()
          .then(() => this.api.execute(this.options.sitekey, { action: this.options.action }))
          .then(send, () => send(null)),
      );
    };

    if (this.form) this.form.addEventListener("submit", this.onSubmit);
  },

  reset() {
    this.input.value = "";

    if (this.api && this.widget !== undefined) this.api.reset(this.widget);
  },

  destroyed() {
    if (this.form && this.onSubmit) this.form.removeEventListener("submit", this.onSubmit);

    if (this.api && this.widget !== undefined && typeof this.api.remove === "function") {
      this.api.remove(this.widget);
    }
  },
};

export default {
  FlashAutoDismiss,
  CopyToClipboard,
  Captcha,
};
