// The presenter window.  Only the file with notes contains this script.
//
// "S" in the slide window opens this same file again with "?presenter" in its
// address.  That window shows the notes and sends commands; the slide window
// moves, and reports where it is.  The slide window never reads the notes.
(function () {
  "use strict";
  const talk = window.talk;
  const build = document.body.dataset.build;

  // Storage may be refused for files, and nothing here depends on it.
  const store = (area, key, value) => {
    try {
      if (value === undefined) return window[area].getItem("talk-" + key);
      window[area].setItem("talk-" + key, value);
    } catch (e) { /* not available */ }
    return null;
  };

  if (!talk.presenting) return audience();
  return presenter();

  /* The slide window */

  function audience() {
    let other = null;
    const report = () => {
      if (other && !other.closed) other.postMessage({ ...talk.state(), build }, "*");
    };
    window.addEventListener("talk:state", report);
    window.addEventListener("message", (e) => {
      const m = e.data;
      if (!m || typeof m !== "object" || !e.source) return;
      if (m.type === "hello") { other = e.source; report(); }
      else if (m.type === "command" && e.source === other) {
        if (m.name === "goTo") talk.goTo(m.value);
        else if (m.name === "blank") talk.blank(m.value);
        else if (m.name === "next") talk.next();
        else if (m.name === "previous") talk.previous();
      }
    });
    window.addEventListener("keydown", (e) => {
      if (e.key.toLowerCase() !== "s" || e.metaKey || e.ctrlKey || e.altKey) return;
      e.preventDefault();
      if (other && !other.closed) return other.focus();
      const address = location.href.replace(/[?#].*$/, "") + "?presenter";
      const opened = window.open(address, "_blank", "popup,width=1280,height=800");
      if (opened) other = opened;
      else console.warn("The browser did not allow the presenter window");
    });
  }

  /* The presenter window */

  function presenter() {
    const slides = Array.from(document.querySelectorAll("#deck > .slide"));
    const outline = talk.outline();
    const deck = window.opener;
    let now = { index: 0, count: slides.length, step: 0, steps: 0, blank: false };
    let shownIndex = -1, heard = 0;

    document.body.classList.add("presenting");
    document.title = "Notes: " + document.title;
    const ui = document.createElement("div");
    ui.id = "presenter";
    ui.innerHTML = `
      <header>
        <span id="place"></span>
        <span id="status" role="status"></span>
        <span id="timer"><b id="elapsed">0:00</b>
          <button id="pause" title="P">Start</button><button id="reset" title="R">Reset</button></span>
        <span id="clock"></span>
      </header>
      <main id="notes" tabindex="-1"></main>
      <aside>
        <h6>Now <em id="steps"></em></h6><div class="preview" id="now"><div class="stage"></div></div>
        <h6>Next</h6><div class="preview" id="next"><div class="stage"></div></div>
        <nav>
          <button id="back" title="Left arrow">Back</button><button id="forward" title="Right arrow">Next</button>
          <button id="blank" title="B">Blank</button><button id="contents" title="T">Slides</button>
          <button id="smaller" title="-" aria-label="Smaller notes">A−</button><button id="larger" title="+" aria-label="Larger notes">A+</button>
        </nav>
      </aside>
      <div id="list" hidden><ol></ol></div>
      <div id="cover"><div><p>Your notes are hidden.</p>
        <p>Move this window to your own screen, then press Return.</p>
        <button id="uncover">Show my notes</button></div></div>`;
    document.body.append(ui);
    const $ = (id) => document.getElementById(id);

    // A window can open on the projector, so notes wait until they are asked for.
    let covered = location.hash !== "#shown";
    $("cover").hidden = !covered;
    function uncover() {
      covered = false;
      $("cover").hidden = true;
      history.replaceState(null, "", "#shown"); // so that a reload does not ask again
      shownIndex = -1;
      show();
    }

    /* Moving */

    const linked = () => deck && !deck.closed;
    function send(name, value) {
      if (deck) { if (linked()) deck.postMessage({ type: "command", name, value }, "*"); return; }
      // Opened by itself, for practice: there is no other window to move.
      const steps = (i) => slides[i].querySelectorAll("[data-step]").length;
      const go = (i, step) => {
        i = Math.max(0, Math.min(slides.length - 1, i));
        now = { ...now, index: i, steps: steps(i), step: Math.min(step, steps(i)) };
      };
      if (name === "goTo") go(value, 0);
      else if (name === "blank") now = { ...now, blank: value };
      else if (now.blank) now = { ...now, blank: false };
      else if (name === "next") {
        if (now.step < now.steps) go(now.index, now.step + 1);
        else if (now.index < slides.length - 1) go(now.index + 1, 0);
      } else if (now.step > 0) go(now.index, now.step - 1);
      else if (now.index > 0) go(now.index - 1, Infinity);
      startTimer();
      show();
    }

    window.addEventListener("message", (e) => {
      const m = e.data;
      if (e.source !== deck || !m || m.type !== "state") return;
      // The slides were exported again and reloaded; get the new notes too.
      if (m.build !== build) return location.reload();
      if (heard && (m.index !== now.index || m.step !== now.step)) startTimer();
      heard = Date.now();
      now = m;
      show();
    });
    const hello = () => { if (linked()) deck.postMessage({ type: "hello" }, "*"); };

    /* Showing */

    function preview(id, slide, step) {
      const stage = $(id).querySelector(".stage");
      stage.replaceChildren();
      $(id).classList.toggle("end", !slide);
      if (!slide) return;
      const copy = slide.cloneNode(true);
      copy.querySelectorAll("template").forEach((t) => t.remove());
      copy.classList.add("current");
      copy.querySelectorAll("[data-step]").forEach((s, i) => s.classList.toggle("shown", i < step));
      stage.append(copy);
    }

    function show() {
      $("place").textContent = `${now.index + 1} / ${slides.length}`;
      $("steps").textContent = now.steps ? `step ${now.step} of ${now.steps}` : "";
      $("now").classList.toggle("blanked", now.blank);
      $("blank").classList.toggle("on", now.blank);
      preview("now", slides[now.index], now.step);
      $("list").querySelectorAll("li").forEach((li, i) =>
        li.classList.toggle("here", i === now.index));
      if (now.index === shownIndex) return;
      shownIndex = now.index;
      preview("next", slides[now.index + 1], Infinity);
      const notes = $("notes");
      notes.replaceChildren();
      if (!covered) {
        const template = slides[now.index].querySelector(":scope > template.notes");
        if (template) {
          notes.append(document.importNode(template.content, true));
          talk.prepare(notes);
        } else {
          notes.innerHTML = '<p class="none">No notes for this slide</p>';
        }
      }
      notes.scrollTop = 0;
    }

    function fit() {
      document.querySelectorAll(".preview").forEach((p) =>
        p.style.setProperty("--preview-scale", p.clientWidth / 1920));
    }
    new ResizeObserver(fit).observe($("now"));

    let size = Number(store("localStorage", "note-size")) || 30;
    function resize(by) {
      size = Math.max(14, Math.min(90, size + by));
      $("notes").style.fontSize = size + "px";
      store("localStorage", "note-size", size);
    }
    resize(0);

    /* Clock and timer */

    // The timer starts with the first move, and can be paused.
    const timer = Object.assign({ total: 0, since: null },
                                JSON.parse(store("sessionStorage", "timer") || "{}"));
    let touched = timer.total > 0 || timer.since !== null;
    const elapsed = () => timer.total + (timer.since === null ? 0 : Date.now() - timer.since);
    const two = (n) => String(n).padStart(2, "0");
    function tick() {
      const s = Math.floor(elapsed() / 1000), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
      $("elapsed").textContent = (h ? h + ":" + two(m) : m) + ":" + two(s % 60);
      $("pause").textContent = timer.since === null ? (timer.total ? "Resume" : "Start") : "Pause";
      $("clock").textContent = new Date().toLocaleTimeString([], { hour: "numeric", minute: "2-digit" });
      let problem = "";
      if (!deck) problem = "Practice: no slide window. Open the file and press S there.";
      else if (deck.closed) problem = "The slide window is closed.";
      else if (heard && Date.now() - heard > 4000) problem = "The slide window is not answering.";
      $("status").textContent = problem;
    }
    function save() { store("sessionStorage", "timer", JSON.stringify(timer)); tick(); }
    function startTimer() { if (!touched && !covered) toggleTimer(); }
    function toggleTimer() {
      touched = true;
      if (timer.since === null) timer.since = Date.now();
      else { timer.total = elapsed(); timer.since = null; }
      save();
    }
    function resetTimer() { timer.total = 0; timer.since = null; touched = false; save(); }

    /* The list of slides */

    const list = $("list");
    let chosen = 0;
    outline.forEach((slide, i) => {
      const li = document.createElement("li");
      li.textContent = slide.title;
      li.className = "kind-" + slides[i].dataset.kind; // "slide" alone would hide it
      li.addEventListener("click", () => { send("goTo", i); toggleList(false); });
      list.firstChild.append(li);
    });
    function choose(n) {
      const items = list.querySelectorAll("li");
      chosen = Math.max(0, Math.min(items.length - 1, n));
      items.forEach((li, i) => li.classList.toggle("chosen", i === chosen));
      items[chosen].scrollIntoView({ block: "nearest" });
    }
    function toggleList(on) {
      list.hidden = on === undefined ? !list.hidden : !on;
      if (!list.hidden) choose(now.index);
    }

    /* Keys and buttons */

    const next = () => send("next"), previous = () => send("previous");
    const blank = () => send("blank", !now.blank);
    const keys = {
      ArrowRight: next, ArrowDown: next, PageDown: next, " ": next, Enter: next,
      ArrowLeft: previous, ArrowUp: previous, PageUp: previous, Backspace: previous,
      Home: () => send("goTo", 0), End: () => send("goTo", slides.length - 1),
      b: blank, ".": blank, t: () => toggleList(), p: toggleTimer, r: resetTimer,
      "+": () => resize(3), "=": () => resize(3), "-": () => resize(-3)
    };
    const listKeys = {
      ArrowDown: () => choose(chosen + 1), ArrowUp: () => choose(chosen - 1),
      PageDown: () => choose(chosen + 10), PageUp: () => choose(chosen - 10),
      Home: () => choose(0), End: () => choose(slides.length - 1),
      Enter: () => { send("goTo", chosen); toggleList(false); },
      Escape: () => toggleList(false), t: () => toggleList(false)
    };
    window.addEventListener("keydown", (e) => {
      if (e.metaKey || e.ctrlKey || e.altKey) return;
      const key = e.key.length === 1 ? e.key.toLowerCase() : e.key;
      let action;
      if (covered) action = key === "Enter" ? uncover : null;
      else if (!list.hidden) action = listKeys[key];
      else action = key === " " && e.shiftKey ? previous : keys[key];
      if (action) { e.preventDefault(); action(); }
    });
    const buttons = { uncover, back: previous, forward: next, blank, contents: () => toggleList(),
                      smaller: () => resize(-3), larger: () => resize(3),
                      pause: toggleTimer, reset: resetTimer };
    for (const [id, action] of Object.entries(buttons)) {
      // Give up the focus, or Space and Return would press the button again.
      $(id).addEventListener("click", (e) => { e.currentTarget.blur(); action(); });
    }

    talk.ready.then(() => {
      if (!deck) now.steps = slides.length ? slides[0].querySelectorAll("[data-step]").length : 0;
      show();
      hello();
      tick();
      setInterval(() => { hello(); tick(); }, 1000);
      document.body.dataset.presenter = "ready";
    });
  }
})();
