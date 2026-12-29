# ox-ia-presenter

Exports an Org lecture to iA Presenter Markdown. `ox-ia-presenter-handoff.org` is the
full specification; this file records decisions made since.

## Test

```sh
emacs -Q --batch -L . -l test/ox-ia-presenter-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . -L ../ox-rlr-typst -l test/ox-talk-handout-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . --eval '(setq byte-compile-error-on-warn t)' -L ../ox-rlr-typst -f batch-byte-compile *.el; rm -f *.elc
emacs -Q --batch -L . -l ox-ia-presenter sample-lecture/pascal-wager.org -f ox-ia-presenter-export-to-file
```

`test/verify/verify.org` is the deck for checking iA Presenter's behavior by eye. Export it the
same way as the sample. Its raw export blocks bypass the exporter's protections on purpose.

The example in `README.org` is tested too.

`test/fixtures/pascal-wager.md` is the expected export of the sample. If the sample or the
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

## Decisions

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
- Title slide: title, subtitle, author, institute, date. `\\` in a keyword starts a new line.
- Footnotes are deferred: left out, with a warning.
- Citations use our own small `ia-presenter` processor, giving (Pascal 1670, 233). Org's
  `basic` writes full names, and `csl` writes HTML here. It calls private `org-cite-basic--`
  functions, so check it after major Org upgrades.
- `#+logo:` puts an image in a second cell of the title slide, relying on iA Presenter's automatic
  side-by-side layout. We add no `Layout:` line, since at the top of the file it might be read as
  metadata.
- Columns: `:layout Title-and-Columns :cells yes`, with `#+begin_cell` to group a column. `cell`
  has no code of its own; any unknown special block just keeps its contents together.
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
