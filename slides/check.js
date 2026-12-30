// Finds slides with too much on them.  Only the temporary page made by
// `ox-talk-slides-check' contains this.  It replaces the page with its report.
(function () {
  "use strict";
  // In pixels of a slide that is 1920 by 1080.  A line of text is measured
  // taller than it looks, so more is allowed from top to bottom.
  const slack = 3, slackBelow = 16;

  function measure(slide) {
    const edge = slide.getBoundingClientRect(), scale = edge.width / 1920;
    const box = (r) => ({ left: (r.left - edge.left) / scale, right: (r.right - edge.left) / scale,
                          top: (r.top - edge.top) / scale, bottom: (r.bottom - edge.top) / scale });
    const inner = (el) => { // without its padding
      const b = box(el.getBoundingClientRect()), s = getComputedStyle(el), n = (v) => parseFloat(v) || 0;
      return { left: b.left + n(s.paddingLeft), right: b.right - n(s.paddingRight),
               top: b.top + n(s.paddingTop), bottom: b.bottom - n(s.paddingBottom) };
    };
    const problems = [], foot = slide.querySelector(":scope > .footnotes");
    let off = 0, wide = 0, tall = 0, low = 0;
    const look = (b, limit, text) => {
      off = Math.max(off, -b.left, -b.top, b.right - 1920, b.bottom - 1080);
      wide = Math.max(wide, limit.left - b.left, b.right - limit.right);
      tall = Math.max(tall, limit.top - b.top, b.bottom - limit.bottom);
      if (text) low = Math.max(low, b.bottom);
    };
    const limitOf = (el) => inner(el.closest(".cell") || slide);

    // Text, by the lines it makes; the boxes around it may be larger or smaller.
    const walker = document.createTreeWalker(slide, NodeFilter.SHOW_TEXT);
    const range = document.createRange();
    while (walker.nextNode()) {
      const node = walker.currentNode, el = node.parentElement;
      if (!node.data.trim() || el.closest(".katex, .footnotes, template, [data-layout=image] > :is(h1, h2), figure")) continue;
      range.selectNodeContents(node);
      const limit = limitOf(el);
      for (const r of range.getClientRects()) if (r.width && r.height) look(box(r), limit, true);
    }
    // KaTeX's inner parts are taller than what they show, so only the width
    // of a formula is measured part by part.
    slide.querySelectorAll(".math").forEach((el) => {
      if (el.closest(".footnotes, figure")) return;
      const limit = limitOf(el), whole = box(el.getBoundingClientRect());
      el.querySelectorAll(".katex-html .base").forEach((part) => {
        const b = box(part.getBoundingClientRect());
        look({ ...b, top: limit.top, bottom: limit.top }, limit);
      });
      if (el.classList.contains("display")) look({ ...whole, left: limit.left, right: limit.left }, limit, true);
    });
    // Cells that grew with their text, tables, and anything from raw HTML.
    slide.querySelectorAll(".cell, table, pre, .slide > *").forEach((el) => {
      if (el.matches(".footnotes, .cells, template, figure.background") || el.closest(".katex")) return;
      const b = box(el.getBoundingClientRect());
      if (el.matches(".cell")) off = Math.max(off, -b.top, b.bottom - 1080);
      else if (el.matches("table, pre")) look(b, limitOf(el), true);
    });

    if (off > slack) problems.push(`runs off the slide by ${Math.round(off)} pixels`);
    else if (tall > slackBelow) problems.push(`is too tall by ${Math.round(tall)} pixels, and goes into the margin`);
    if (off <= slack && wide > slack) problems.push(`is too wide by ${Math.round(wide)} pixels`);
    if (foot) {
      const over = low - box(foot.getBoundingClientRect()).top;
      if (over > slackBelow) problems.push(`runs into its footnotes by ${Math.round(over)} pixels`);
      if (box(foot.getBoundingClientRect()).top < 0) problems.push("has more footnotes than fit");
    }
    // An image takes the room that the text leaves, which may be almost none.
    slide.querySelectorAll(":is(.slide, .cell) > figure:not(.background) .picture").forEach((el) => {
      const b = box(el.getBoundingClientRect()), w = b.right - b.left, h = b.bottom - b.top;
      if (Math.max(w, h) < 250) problems.push(`leaves little room for an image (${Math.round(w)} by ${Math.round(h)} pixels)`);
    });
    return problems;
  }

  const report = (value) => {
    const pre = document.createElement("pre");
    pre.id = "talk-report";
    // Encoded, so that nothing in it can look like HTML.
    pre.textContent = encodeURIComponent(JSON.stringify(value));
    document.documentElement.replaceChildren(pre);
  };
  window.talk.ready.then(() => document.fonts.ready).then(() => {
    const titles = window.talk.outline();
    const slides = Array.from(document.querySelectorAll("#deck > .slide"));
    report({ count: slides.length, slides: slides.map((slide, i) => ({
      slide: i + 1, line: Number(slide.dataset.line) || 1,
      title: titles[i].title, problems: measure(slide)
    })).filter((s) => s.problems.length) });
  }).catch((e) => report({ error: String(e) }));
})();
