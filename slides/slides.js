// Shows one slide at a time.  The page offers window.talk, and reports every
// change with a "talk:state" event.  In the presenter window, which presenter.js
// fills, this only gets the slides ready.
(function () {
  "use strict";
  const deck = document.getElementById("deck");
  const slides = Array.from(deck.querySelectorAll(":scope > .slide"));
  const store = document.getElementById("talk-images");
  const images = store ? JSON.parse(store.textContent) : {};
  const presenting = new URLSearchParams(location.search).has("presenter");
  let index = 0, step = 0, blank = false;

  // Read before math is drawn, which would repeat its text.  The notes are
  // empty strings in a file without notes.
  const outline = slides.map((slide, i) => {
    const heading = slide.querySelector("h1, h2, h3");
    const text = (heading || slide).textContent.replace(/\s+/g, " ").trim();
    const notes = slide.querySelector(":scope > template.notes");
    return { index: i, title: text.slice(0, 80) || "Slide " + (i + 1),
             notes: notes ? notes.innerHTML : "" };
  });

  // Images are kept once, however often they are used.  Their shape is needed
  // to make them as large as fits.  Math is drawn here too.
  function prepare(root) {
    const waiting = [];
    root.querySelectorAll("[data-image]").forEach((el) => {
      waiting.push(new Promise((done) => {
        const finish = () => {
          const w = el.naturalWidth || el.videoWidth, h = el.naturalHeight || el.videoHeight;
          if (w && h) el.style.setProperty("--ratio", w / h);
          done();
        };
        el.addEventListener(el.tagName === "VIDEO" ? "loadedmetadata" : "load", finish, { once: true });
        el.addEventListener("error", finish, { once: true });
        el.src = images[el.dataset.image];
      }));
    });
    if (window.katex) {
      root.querySelectorAll(".math").forEach((el) => {
        const display = el.classList.contains("display");
        window.katex.render(el.textContent, el, { displayMode: display, throwOnError: false });
      });
    }
    return Promise.all(waiting);
  }

  const stepsOf = (slide) => Array.from(slide.querySelectorAll("[data-step]"));

  function state() {
    return { type: "state", index, count: slides.length, step,
             steps: slides.length ? stepsOf(slides[index]).length : 0, blank };
  }

  function show() {
    slides.forEach((s, i) => s.classList.toggle("current", i === index));
    if (slides.length) stepsOf(slides[index]).forEach((s, i) => s.classList.toggle("shown", i < step));
    document.body.classList.toggle("blank", blank);
    const address = "#/" + (index + 1);
    if (location.hash !== address) history.replaceState(null, "", address);
    window.dispatchEvent(new CustomEvent("talk:state", { detail: state() }));
  }

  // Slides are counted from 0 here, and from 1 in the address.
  function goTo(n, atStep) {
    if (!slides.length || !Number.isFinite(n)) return;
    index = Math.max(0, Math.min(slides.length - 1, Math.trunc(n)));
    const steps = stepsOf(slides[index]).length;
    step = Math.max(0, Math.min(steps, atStep || 0));
    show();
  }
  function next() {
    if (blank) return setBlank(false);
    if (step < state().steps) { step += 1; show(); }
    else if (index < slides.length - 1) goTo(index + 1);
  }
  function previous() {
    if (blank) return setBlank(false);
    if (step > 0) { step -= 1; show(); }
    else if (index > 0) goTo(index - 1, Infinity);
  }
  function setBlank(on) { blank = Boolean(on); show(); }

  function fit() {
    document.documentElement.style.setProperty(
      "--scale", Math.min(window.innerWidth / 1920, window.innerHeight / 1080));
  }
  function toggleFullScreen() {
    if (document.fullscreenElement) document.exitFullscreen();
    else if (document.documentElement.requestFullscreen) document.documentElement.requestFullscreen();
  }

  const keys = {
    ArrowRight: next, ArrowDown: next, PageDown: next, " ": next, Enter: next,
    ArrowLeft: previous, ArrowUp: previous, PageUp: previous, Backspace: previous,
    Home: () => goTo(0), End: () => goTo(slides.length - 1),
    b: () => setBlank(!blank), ".": () => setBlank(!blank), f: toggleFullScreen
  };
  if (!presenting) window.addEventListener("keydown", (e) => {
    if (e.metaKey || e.ctrlKey || e.altKey) return;
    if (/^(INPUT|TEXTAREA|SELECT|VIDEO)$/.test(e.target.tagName || "")) return;
    const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
    const action = key === " " && e.shiftKey ? previous : keys[key];
    if (action) { e.preventDefault(); action(); }
  });

  // A swipe or a tap, for a tablet.
  let touch = null;
  if (!presenting) window.addEventListener("touchstart", (e) => {
    touch = e.touches.length === 1 ? { x: e.touches[0].clientX, y: e.touches[0].clientY } : null;
  }, { passive: true });
  if (!presenting) window.addEventListener("touchend", (e) => {
    if (!touch || e.target.closest("a, video")) return;
    const dx = e.changedTouches[0].clientX - touch.x, dy = e.changedTouches[0].clientY - touch.y;
    if (Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(dy)) (dx < 0 ? next : previous)();
    else if (Math.abs(dx) < 10 && Math.abs(dy) < 10) next();
    touch = null;
  });

  let idle;
  if (!presenting) window.addEventListener("mousemove", () => {
    document.body.classList.remove("idle");
    clearTimeout(idle);
    idle = setTimeout(() => document.body.classList.add("idle"), 2000);
  });

  const fromAddress = () => {
    const m = /^#\/(\d+)$/.exec(location.hash);
    return m ? Number(m[1]) - 1 : 0;
  };
  if (!presenting) window.addEventListener("hashchange", () => { if (fromAddress() !== index) goTo(fromAddress()); });
  window.addEventListener("resize", fit);

  window.talk = { goTo, next, previous, blank: setBlank, state, prepare,
                  presenting, outline: () => outline.map((s) => ({ ...s })),
                  ready: prepare(deck) };
  fit();
  if (!presenting) goTo(fromAddress());
  window.talk.ready.then(() => { document.body.dataset.ready = "yes"; });
})();
