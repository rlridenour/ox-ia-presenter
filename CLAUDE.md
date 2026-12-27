# ox-ia-presenter

Exports an Org lecture to iA Presenter Markdown. `ox-ia-presenter-handoff.org` is the
full specification; this file records decisions made since.

## Test

```sh
emacs -Q --batch -L . -l test/ox-ia-presenter-test.el -f ert-run-tests-batch-and-exit
emacs -Q --batch -L . --eval '(setq byte-compile-error-on-warn t)' -f batch-byte-compile *.el; rm -f *.elc
emacs -Q --batch -L . -l ox-ia-presenter sample-lecture/pascal-wager.org -f ox-ia-presenter-export-to-file
```

`test/verify/verify.org` is the deck for checking iA Presenter's behavior by eye. Export it the
same way as the sample. Its raw export blocks bypass the exporter's protections on purpose.

`test/fixtures/pascal-wager.md` is the expected export of the sample. If the sample or the
format changes on purpose, export again, read the diff, and copy the new file over it.
Tabs in the fixtures are significant.

## Layout

- `ox-talk-core.el`: sorts a parsed document into slides, notes, and handout text, and finds
  broken blocks. Must stay free of anything specific to iA Presenter; a handout exporter
  will reuse it.
- `ox-ia-presenter.el`: backend, linter, commands. The parse-tree filter rebuilds the tree
  with only slides, so handout text is never converted.
- Converters mark lines that iA Presenter shows without a tab (images, tables, code, display
  math). On slides those lines get no tab; in notes they are dropped. New converters must
  keep to this, since it is what stops notes from leaking onto the screen.

## Decisions

- Slide titles go on the `#+begin_slide` line. A headline inside a slide or note block, or an
  unclosed one, stops the export, because Org drops such blocks silently.
- Lists, tables, and images outside slide blocks are handout text.
- Every level 1 and 2 headline makes a slide unless it is itself tagged `:noslide:`.
- Title slide: title, subtitle, author, institute, date. `\\` in a keyword starts a new line.
- Footnotes are deferred: left out, with a warning.
- Citations use our own small `ia-presenter` processor, giving (Pascal 1670, 233). Org's
  `basic` writes full names, and `csl` writes HTML here. It calls private `org-cite-basic--`
  functions, so check it after major Org upgrades.
- A table's first row is always its header.
- Underlining becomes italics; iA Presenter has none.
- `snake_case` becomes a subscript unless the file has `#+options: ^:{}` (Org's default).
- Macros do not work on the `#+begin_slide` line (Org does not expand them there).

## iA Presenter facts

Known, from iA's documentation or the files inside the app (2.1.7):
- `Layout: NAME` exists; names and examples are in the app's `Contents/Resources/layouts.json`.
- Table syntax has a divider row under the first row.
- The Markdown importer splits at headings; on iPad and iPhone it imports only text.

Not yet verified in the app (milestone 2):
- what is visible without a tab from inside a note
- the escapes `\//`, `\#`, `\---`, `\$`, `\==`
- nested lists: we write a tab, then four spaces per level
- untabbed tables, code, and display math directly under a tabbed line
- image option lines; how each layout looks
- whether `open -a "iA Presenter" file.md` opens a Markdown file
