# ox-ia-presenter

Exports an Org lecture to iA Presenter, to handouts, and to HTML slides. The specifications are
`ox-ia-presenter-handoff.org` and `html-slides-handoff.org`; this file records decisions made since.

## Test

```sh
emacs -Q --batch -L . -l test/ox-ia-presenter-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . -L ../ox-rlr-typst -l test/ox-talk-handout-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . -l test/ox-talk-slides-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . --eval '(setq byte-compile-error-on-warn t)' -L ../ox-rlr-typst -f batch-byte-compile *.el; rm -f *.elc
emacs -Q --batch -L . -l ox-ia-presenter sample/sample.org -f ox-ia-presenter-export-to-file
emacs -Q --batch -L . -l ox-talk-slides sample/sample.org -f ox-talk-slides-export-to-html
emacs -Q --batch -L . -l ox-talk-slides sample/sample.org -f ox-talk-slides-check
```

After changing anything in `slides/`, pack it again (a test fails if you forget):

```sh
emacs -Q --batch -l slides/build.el -f ox-talk-slides-build
```

Tests cannot see the slides. After changing CSS, save every slide as an image with headless Chrome and
look at them, in both themes; `talk.goTo(n, Infinity)` in the page shows slide n with all its steps.

`test/verify/verify.org` is the deck for checking iA Presenter's behavior by eye. Export it the
same way as the sample. Its raw export blocks bypass the exporter's protections on purpose.

The example in `README.org` is tested too.

`test/fixtures/sample.md` is the expected export of the sample. If the sample or the
format changes on purpose, export again, read the diff, and copy the new file over it.
Tabs in the fixtures are significant.

## Layout

- `ox-talk-core.el`: sorts a parsed document into slides, notes, and handout text, and finds
  broken blocks. Must stay free of anything specific to iA Presenter; a handout exporter
  will reuse it.
- `ox-ia-presenter.el`: backend, linter, commands, native documents. The parse-tree filter rebuilds the tree
  with only slides, so handout text is never converted.
- Converters mark lines that iA Presenter shows without a tab (images, tables, code, display
  math). On slides those lines get no tab; in notes they are dropped. New converters must
  keep to this, since it is what stops notes from leaking onto the screen.

- `ox-talk-handout.el`: the handout. PDF through Typst, derived from the user's `ox-rlr-typst`
  (its own repository). HTML is derived from Org's. `ox-talk-handout--prepare`
  removes notes before conversion, for both.

- `ox-talk-slides.el`: the HTML slides, derived from Org's `html`. `slides/` holds the style sheets,
  script, and KaTeX as ordinary files; `slides/build.el` packs them into `ox-talk-slides-assets.el`.
  In the page they come in this order: `structure.css` (positions and scaling), `base.css` (how the settings are used),
  `light.css` (settings only), and then the chosen theme. `check.js` is only in the page that is measured.

## Decisions

HTML slides (milestones are in `html-slides-handoff.org`; 1 to 3 are done):
- Our own script, not reveal.js. The page offers `window.talk` and sends `talk:state` events with
  `{type, index, count, step, steps, blank}`. Slides count from 0 there and from 1 in the address.
- `NAME-slides.html` never has notes; they are taken out of the tree before conversion. `NAME-presenter.html`
  has them in `<template class="notes">`, which browsers never display. Only it contains `presenter.js` and `.css`.
- Footnotes in a note are numbered and printed apart. Numbered together, a private one would be on the slide.
- `S` opens the same file with `?presenter`. Messages, by `postMessage` with target `*`: the presenter sends
  `hello` every second and `{type: "command", name, value}`; the slides answer with the state and a `build` hash of
  the content, so the presenter reloads itself after a new export. The slides are the only source of the position.
- The presenter window starts covered, since it may open on the projector. `#shown` in its address skips that.
- Opened without a slide window, it moves by itself, for practice. `talk.outline()` gives index, title, and notes.
- In the presenter window, `.slide` and `#deck` rules still apply; do not reuse those names.
- Steps: `:steps yes` on the slide line, `#+attr_slides: :steps yes` above a list, `:step yes` above
  anything. The nearest list with `:steps` wins. Each sub-item is its own step. Going back shows all steps.
- The slides open with `ox-talk-slides-browser`, by default `browse-url-chrome`, since `F` works best in Chromium. The
  user's `browse-url-chrome-program` is Helium. Handouts open in the usual browser.
- Arguments in standard form: a numbered list under `#+attr_typst: :wrap standard-form`, which the user's lectures had
  already. `ox-talk-standard-form-p` is for slides and HTML handouts; PDFs use the user's Typst package. No
  "therefore" sign. The line belongs to the last premise, so that with steps it comes before the conclusion.
- SF Pro is not embedded (Apple's license); the theme asks for the system font. KaTeX's fonts are embedded.
- Images are stored once, in JSON at the end, and set by the script, which also passes their shape to the
  CSS so that they fill the space with the caption right below.
- Default image size is `contain`; for a background and for `:layout Image` it is `cover`.
- The title is a cell in Columns, Split, Grid, and the Caption layouts, as in iA Presenter.
- KaTeX uses class names such as `text` inside formulas. Always write `.slide > .text`, never `.text`.
- Footnotes are numbered from 1 on each slide.
- Themes: `#+slide_theme:` or `ox-talk-slides-theme`. The user's folder comes before the built-in ones. An unknown
  theme stops the export. The light theme is always underneath, so older themes survive new settings.
- `dark.css` repeats every setting, so that a copy of it is complete. A test keeps all but the colors the same, so
  change a size in both files.
- `--picture-background` is transparent in both themes: the user has logos in white for the dark one.
- `ox-talk-slides-check` runs Chrome with `--dump-dom` on a temporary page without notes, whose script replaces the
  page with its report. Lines are kept as text properties set on the export's copy of the buffer, before
  included files and macros are expanded. Text is measured line by line, and KaTeX only by its `.base` parts.
- iPad app (milestone 4): separate from slipshow-presenter, with Pencil drawing that is not saved.
- Not seen working: Safari, a projector, a remote, AirPlay.

Handouts:
- Slides are boxed by default; `#+handout_slides:` and `:handout` give boxed, plain, or no.
- Images are left out unless `#+attr_handout: :image yes` is above them (or above their slide),
  or `#+handout_images: yes` is in the file. The user's are mostly decoration. Slides and cells
  that held only images go too; headlines stay.
- Notes are deleted from the tree. `#+begin_notes` and broken blocks stop the export.
- Only the cited entries are embedded in the Typst file, copied from the bibliography. Typst
  rejects a whole file for one bad entry, and the user's main one is large.
- Cite with `label("key")`; `<key>` fails for keys such as `:2010aa`.
- The template is a string in the Lisp file because only `.el` files are copied to `user-lisp`.
- Typst runs with `--root /`, so images may be anywhere.
- HTML: one backend, `talk-handout-html`, for web pages and, with `:handout-canvas`, for Canvas.
  Styles are inline because Canvas drops style sheets.
- Canvas facts, from `canvas_sanitize.rb` in instructure/canvas-lms (read 2026-12-29): borders,
  flex, and padding are kept; `font-weight`, `style` and `script` elements, and `data:` images
  are not. Equations are `img.equation_image` with a doubly encoded `/equation_images/` address.
- Uploading rebinds `canvas-org-export-body` around the user's `canvas-page-upload`
  (rlr-canvas repository). It must never reach Org's own HTML export, which includes notes.
- The user checked a real Canvas page: boxes, columns, and formulas work. Uploading images to Canvas is not built.

Presentations:

- Slide titles go on the `#+begin_slide` line. A headline inside a slide or note block, or an
  unclosed one, stops the export, because Org drops such blocks silently.
- Lists, tables, and images outside slide blocks are handout text.
- Every level 1 and 2 headline makes a slide unless it is itself tagged `:noslide:`.
- Title slide: title, subtitle, author, date. The author is split at commas, or at semicolons if it has any, as in the
  user's `ox-rlr-mosaic`. `#+institute:` is no longer read (the linter says so); lines after the name still have the
  class `institute`. `\\` in a keyword starts a new line.
- Footnotes are left out, with a warning. HTML slides do show them.
- Citations use our own small `ia-presenter` processor, giving (Pascal 1670, 233). Org's
  `basic` writes full names, and `csl` writes HTML here. It calls private `org-cite-basic--`
  functions, so check it after major Org upgrades.
- `#+logo:` puts an image in a second cell of the title slide, relying on iA Presenter's automatic
  side-by-side layout. We add no `Layout:` line, since at the top of the file it might be read as
  metadata.
- Columns: `:layout Title-and-Columns :cells yes`, with `#+begin_cell The heading` to group a
  column. The heading is optional.
- An image's caption is a level 4 heading below it.
- A table's first row is always its header.
- Underlining becomes italics; iA Presenter has none.
- `snake_case` becomes a subscript unless the file has `#+options: ^:{}` (Org's default).
- The native document is the main route. Re-export replaces `text.md` and our own images, and
  keeps `info.json` and anything added in the app. Hashes of the last export are kept in
  `ox-ia-presenter-state-file`, not in the document, since the app may drop unknown files.
- If `text.md` was edited in the app, ask, then keep a copy as `NAME-replaced-DATE.md`.
- Macros do not work on the `#+begin_slide` line (Org does not expand them there).

## iA Presenter facts (2.1.7)

Checked by the user in the app, by pasting `test/verify/verify.md`:
- In a note, tables, code blocks, and headings are shown to the audience. Footnotes and
  nested lists (four spaces) are not.
- Only `$...$` and `$$...$$` render. `\(...\)` and `\[...\]` do not, despite iA's guide.
- The escapes `\//`, `\#`, `\---`, `\>`, `\|`, `\$`, `\==`, `\<` work. `//` lines are comments.
- Nested lists work with either four spaces or a tab per level, after the first tab.
- Tables and code work untabbed, directly under a tabbed line. `:cells yes` works.
- `![](path)` images do not show when pasted; content blocks (`/assets/x.png`) do.
- File > Import starts a slide at every heading and also at `---`, so it is unusable for our
  files. Paste, or use the native document.

From iA's files:
- Themes set text placement per layout (`--text-*-align-layout-*` in `Resources/Themes`). Helvetica and
  Garamond place Cover, Title, Section, and Default alike; by default only Title is centered.
- `Layout: NAME` exists; see the app's `Contents/Resources/layouts.json`.
- A document is a folder with `text.md`, `info.json`, `assets/`, and `thumb.png` (made by the
  app). Undocumented; copied from a document the app saved.

Checked by the user with a native document:
- Documents open correctly. Re-exporting keeps the theme, and the app picks up the change even
  while the document is open.
- Content blocks, `size`, `background`, and `opacity` work, and so do all the layouts.
- `$$` math in a note is shown to the audience.
- Math works next to punctuation but not right after a letter, so `F_{Q}` becomes `$F_{Q}$`.
- A `#+logo:` image appears on the right of the title slide.
- `title:` on a content block is not a visible caption. A `####` heading under the image is.

Not yet verified:
- the columns and grids in `sample/sample.org`; `y: top`
- math followed directly by a letter, as in `$n$th` (the linter warns)
- whether an image in a note is visible (we drop it)
- opening a document on iPad or iPhone
