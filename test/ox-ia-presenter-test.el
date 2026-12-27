;;; ox-ia-presenter-test.el --- Tests -*- lexical-binding: t; -*-

;;; Commentary:

;; emacs -Q --batch -L . -l test/ox-ia-presenter-test.el -f ert-run-tests-batch-and-exit
;;
;; Expected text is written with ⇥ for a tab, and failures show it that way.

;;; Code:

(require 'ert)
(require 'ox-ia-presenter)

(defconst ox-ia-presenter-test-dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defun ox-ia-presenter-test-visible (string)
  "Show the tabs in STRING."
  (replace-regexp-in-string "\t" "⇥" string))

(defun ox-ia-presenter-test-export (org)
  "Export the string ORG, showing tabs."
  (with-temp-buffer
    (setq default-directory (expand-file-name "fixtures/" ox-ia-presenter-test-dir))
    (insert org)
    (let ((org-inhibit-startup t)) (org-mode))
    (ox-ia-presenter-test-visible (org-export-as 'ia-presenter))))

(defun ox-ia-presenter-test-slide (body &optional line)
  "Export a slide block containing BODY, with LINE after \"#+begin_slide\"."
  (string-trim-right
   (ox-ia-presenter-test-export
    (format "#+begin_slide %s\n%s\n#+end_slide\n" (or line "") body))))

(defun ox-ia-presenter-test-note (body)
  "Export a note containing BODY on a slide titled S; return only the note."
  (let ((out (ox-ia-presenter-test-export
              (format "#+begin_slide S\n#+end_slide\n#+begin_note\n%s\n#+end_note\n"
                      body))))
    (should (string-prefix-p "### S\n" out))
    (string-trim (substring out (length "### S")))))

(defun ox-ia-presenter-test-file (name)
  "Return the contents of file NAME, relative to the test directory."
  (with-temp-buffer
    (insert-file-contents (expand-file-name name ox-ia-presenter-test-dir))
    (buffer-string)))

(defun ox-ia-presenter-test-lint (org)
  "Return the lint findings for the string ORG."
  (with-temp-buffer
    (setq default-directory (expand-file-name "fixtures/" ox-ia-presenter-test-dir))
    (insert org)
    (let ((org-inhibit-startup t)) (org-mode))
    (ox-ia-presenter-lint-buffer)))

;;; Whole documents

(ert-deftest ox-ia-presenter-handoff-example ()
  (should (equal (ox-ia-presenter-test-export
                  (ox-ia-presenter-test-file "fixtures/handoff.org"))
                 (ox-ia-presenter-test-visible
                  (ox-ia-presenter-test-file "fixtures/handoff.md")))))

(ert-deftest ox-ia-presenter-sample ()
  (let ((out (ox-ia-presenter-test-export
              (ox-ia-presenter-test-file "../sample-lecture/pascal-wager.org"))))
    (should (equal out (ox-ia-presenter-test-visible
                        (ox-ia-presenter-test-file "fixtures/pascal-wager.md"))))
    ;; Handout text, HTML, entities, and markers.
    (should-not (string-match-p "Blaise\\|</?[a-z]\\|&[#a-z]\\|[\uE000-\uE002]" out))))

(ert-deftest ox-ia-presenter-original-sample-is-refused ()
  (should (equal (mapcar #'car
                         (ox-ia-presenter-test-lint
                          (ox-ia-presenter-test-file "fixtures/original-sample.org")))
                 '(21 38 71 91 107 118)))
  (should-error (ox-ia-presenter-test-export
                 (ox-ia-presenter-test-file "fixtures/original-sample.org"))
                :type 'user-error))

;;; Sorting

(ert-deftest ox-ia-presenter-notes-attach-to-nearest-slide ()
  (should (equal (ox-ia-presenter-test-export "#+title: T
#+options: author:nil date:nil
#+begin_note
zero
#+end_note
* H
handout
#+begin_note
one
#+end_note
*** Deep
#+begin_note
two
#+end_note
#+begin_slide S
#+begin_note
nested
#+end_note
text
#+end_slide
#+begin_note
after
#+end_note
")
                 "# T\n\nzero\n\n---\n\n## H\n\none\n\ntwo\n\n---\n
### S\n⇥text\n\nnested\n\nafter\n")))

(ert-deftest ox-ia-presenter-headline-tags ()
  (should (equal (ox-ia-presenter-test-export
                  "* A :noslide:\n** B\n** C :noexport:\n*** D\n* E\n")
                 "### B\n\n---\n\n## E\n")))

(ert-deftest ox-ia-presenter-buried-blocks-are-found ()
  (should (equal (ox-ia-presenter-test-export
                  "- item\n  #+begin_slide S\n  a\n  #+end_slide\n")
                 "### S\n⇥a\n")))

(ert-deftest ox-ia-presenter-slide-line ()
  (should (equal (ox-talk-parse-slide-line "Four states :layout Split :cells yes")
                 '("Four states" ("layout" . "Split") ("cells" . "yes"))))
  (should (equal (ox-talk-parse-slide-line ":cells :layout \"Title-and-Columns\"")
                 '(nil ("cells" . "") ("layout" . "Title-and-Columns"))))
  (should (equal (ox-talk-parse-slide-line "Kant: a start") '("Kant: a start")))
  (should (equal (ox-talk-parse-slide-line nil) '(nil))))

(ert-deftest ox-ia-presenter-macros-and-includes ()
  (should (equal (ox-ia-presenter-test-export
                  "#+macro: who Plato\n#+begin_slide S\n{{{who}}}\n#+end_slide\n")
                 "### S\n⇥Plato\n"))
  (should (string-match-p "### Four states of mind"
                          (ox-ia-presenter-test-export
                           "#+include: \"handoff.org\"\n"))))

;;; The numbered pitfalls

(ert-deftest ox-ia-presenter-1-line-wrapping ()
  (should (equal (ox-ia-presenter-test-slide
                  "one\ntwo *bold\nstill*\n\n- item\n  wrapped\n\n#+begin_quote\nq\nr\n\ns\n#+end_quote")
                 "⇥one two **bold still**\n⇥- item wrapped\n⇥> q r\n⇥>\n⇥> s"))
  (should (equal (ox-ia-presenter-test-slide "one\\\\\ntwo") "⇥one\n⇥two")))

(ert-deftest ox-ia-presenter-2-blank-lines-and-cells ()
  (should (equal (ox-ia-presenter-test-slide "a\n\nb" "S") "### S\n⇥a\n⇥b"))
  (should (equal (ox-ia-presenter-test-slide "a\n\nb" "S :cells yes")
                 "### S\n\n⇥a\n\n⇥b"))
  (should (equal (ox-ia-presenter-test-slide "a" "S :layout Split")
                 "Layout: Split\n\n### S\n⇥a")))

(ert-deftest ox-ia-presenter-3-separators ()
  (should (equal (ox-ia-presenter-test-export "* A\n* B\n") "## A\n\n---\n\n## B\n")))

(ert-deftest ox-ia-presenter-4-horizontal-rules ()
  (should (equal (ox-ia-presenter-test-slide "a\n\n-----\n\nb") "⇥a\n⇥b"))
  (should (equal (ox-ia-presenter-test-note "a\n\n-----\n\nb") "a\n\nb")))

(ert-deftest ox-ia-presenter-5-notes-do-not-leak ()
  (dolist (hidden '("[[file:refs.png]]"
                    "| a | b |"
                    "#+begin_src elisp\n(car x)\n\n(cdr x)\n#+end_src"
                    "#+begin_example\nx\n#+end_example"
                    ": fixed"
                    "\\[ p \\to q \\]"
                    "$$ p $$"
                    "\\begin{align}\np\n\\end{align}"))
    (ert-info (hidden)
      (let ((body (format "before\n\n%s\n\nafter" hidden)))
        (should (equal (ox-ia-presenter-test-note body) "before\n\nafter"))
        (should (equal (mapcar #'butlast
                               (ox-ia-presenter-test-lint
                                (format "#+begin_note\n%s\n#+end_note\n" body)))
                       '((4 warning)))))))
  ;; Buried in a paragraph, a list, or a quotation.
  (should (equal (ox-ia-presenter-test-note "see [[file:a.png]] this") "see\nthis"))
  (should (equal (ox-ia-presenter-test-note "- see\n\n  | a |\n- b") "- see\n- b"))
  (should (equal (ox-ia-presenter-test-note "- a\n  - b") "- a\n    - b"))
  (should (equal (ox-ia-presenter-test-note "#+begin_quote\nq\n\n| a |\n#+end_quote")
                 "> q\n>")))

(ert-deftest ox-ia-presenter-6-accidental-syntax ()
  (should (equal (ox-ia-presenter-test-note "// x") "\\// x"))
  (should (equal (ox-ia-presenter-test-note "a\\\\\n#x") "a\n\\#x"))
  (should (equal (ox-ia-presenter-test-note "#hash") "\\#hash"))
  (should (equal (ox-ia-presenter-test-note "--- x") "— x"))
  ;; With special strings off, the dashes stay and must be escaped.
  (should (equal (ox-ia-presenter-test-export
                  "#+options: -:nil\n* A\n#+begin_note\n--- x\n#+end_note\n")
                 "## A\n\n\\--- x\n"))
  (should (equal (ox-ia-presenter-test-note "> x") "\\> x"))
  (should (equal (ox-ia-presenter-test-slide "costs $2, a==b, <b>")
                 "⇥costs \\$2, a\\==b, \\<b>")))

(ert-deftest ox-ia-presenter-7-tables-and-code ()
  (should (equal (ox-ia-presenter-test-slide "| a | $2 |\n| b | *c* |")
                 "| a | \\$2 |\n|:--|:--|\n| b | **c** |"))
  (should (equal (ox-ia-presenter-test-slide "| <c> | <r> |\n| a | b |\n|---+---|\n| 1 | 2 |")
                 "| a | b |\n|:-:|--:|\n| 1 | 2 |"))
  (should (equal (ox-ia-presenter-test-slide "#+begin_src elisp\n(a)\n\n  (b)\n#+end_src")
                 "```elisp\n(a)\n\n  (b)\n```")))

(ert-deftest ox-ia-presenter-8-nested-lists ()
  (should (equal (ox-ia-presenter-test-slide "1. a\n   - b\n     - c\n2. d\n10. [@10] e")
                 "⇥1. a\n⇥    - b\n⇥        - c\n⇥2. d\n⇥10. e"))
  (should (equal (ox-ia-presenter-test-slide "- [X] a\n- [ ] b\n- t :: d")
                 "⇥- [x] a\n⇥- [ ] b\n⇥- **t:** d")))

(ert-deftest ox-ia-presenter-9-real-characters ()
  (should (equal (ox-ia-presenter-test-slide "a---b, 1--2, c... \\alpha é")
                 "⇥a—b, 1–2, c… α é"))
  (should (equal (ox-ia-presenter-test-export
                  "#+options: ':t\n#+begin_slide\n\"It's\"\n#+end_slide\n")
                 "⇥“It’s”\n")))

(ert-deftest ox-ia-presenter-10-no-html ()
  (should (equal (ox-ia-presenter-test-slide
                  "_u_ +s+ /i/ =v= ~c~ x_{1} <2026-12-23 Wed>")
                 "⇥*u* ~~s~~ *i* `v` `c` x₁ 2026-12-23 Wed")))

;;; Other content

(ert-deftest ox-ia-presenter-images ()
  (should (equal (ox-ia-presenter-test-slide
                  "#+attr_presenter: :size cover :background true\n[[file:img/my cave.png]]" "S")
                 "### S\n![](img/my%20cave.png)\nsize: cover\nbackground: true"))
  (should (equal (ox-ia-presenter-test-slide "#+caption: The /cave/\n[[file:a.png]]")
                 "![The *cave*](a.png)")))

(ert-deftest ox-ia-presenter-math ()
  (should (equal (ox-ia-presenter-test-slide "if \\(p \\to q\\) and $r$ then \\[ s\n\\] end")
                 "⇥if $p \\to q$ and $r$ then\n$$s$$\n⇥end"))
  (should (equal (ox-ia-presenter-test-slide "\\( x \\) x_{1} y^{n+1} z_{Q}")
                 "⇥$x$ x₁ yⁿ⁺¹ z$_{Q}$"))
  (should (equal (ox-ia-presenter-test-slide "\\begin{align*}\na &= b \\\\\nc &= d\n\\end{align*}")
                 "$$\\begin{aligned} a &= b \\\\ c &= d \\end{aligned}$$")))

(ert-deftest ox-ia-presenter-links ()
  (should (equal (ox-ia-presenter-test-export
                  "* A :noslide:\n#+begin_slide\n[[https://ia.net][iA]] [[https://ia.net]] [[*A]] [[nowhere][x]]\n#+end_slide\n")
                 "⇥[iA](https://ia.net) <https://ia.net> A x\n")))

(ert-deftest ox-ia-presenter-citations ()
  ;; Even when the user's own default is another processor.
  (let ((org-cite-export-processors '((t csl))))
    (should (equal (ox-ia-presenter-test-export
                    "#+bibliography: refs.bib\n#+begin_slide\nWager [cite:@pascal1670 233].\n#+end_slide\n")
                   "⇥Wager (Pascal 1670, 233).\n"))
    (should (equal (ox-ia-presenter-test-export
                    "#+bibliography: refs.bib\n#+begin_slide\n[cite/t:@pascal1670] [cite:see @pascal1670; @three2001 p. 2]\n#+end_slide\n")
                   "⇥Pascal (1670) (see Pascal 1670; Adams et al. 2001, p. 2)\n"))))

(ert-deftest ox-ia-presenter-raw-markdown ()
  (should (equal (ox-ia-presenter-test-slide
                  "a\n#+begin_export ia-presenter\n⇥# raw *x*\n\ny: 1\n#+end_export")
                 "⇥a\n⇥# raw *x*\n\ny: 1")))

(ert-deftest ox-ia-presenter-raw-markdown-keeps-tabs ()
  (should (equal (ox-ia-presenter-test-slide
                  "#+begin_export ia-presenter\n\tone\n\ttwo\n#+end_export")
                 "⇥one\n⇥two"))
  (should (equal (ox-ia-presenter-test-slide
                  "- a\n  #+begin_export ia-presenter\n  x\n    y\n  #+end_export")
                 "⇥- a\nx\n  y")))

(ert-deftest ox-ia-presenter-titles-are-not-line-escaped ()
  (should (equal (ox-ia-presenter-test-slide "a" "1. The *first* reason")
                 "### 1. The **first** reason\n⇥a"))
  (should (equal (ox-ia-presenter-test-export "* 2. \\(p\\) costs $5\n")
                 "## 2. $p$ costs \\$5\n")))

;;; Linter

(ert-deftest ox-ia-presenter-lint-structure ()
  (should (equal (mapcar (lambda (p) (list (car p) (cadr p)))
                         (ox-ia-presenter-test-lint
                          "* A\n#+begin_note\nx\n* B\n#+begin_slide S\ny\n#+end_slide\n"))
                 '((2 error))))
  ;; Text that only looks like a block.
  (should-not (ox-ia-presenter-test-lint
               "#+begin_src org\n,#+begin_slide\n#+begin_note\n#+end_src\n* A\n")))

(ert-deftest ox-ia-presenter-lint-warnings ()
  (should (equal (mapcar #'caddr
                         (ox-ia-presenter-test-lint
                          "#+begin_slide S :layout Nope :color red
[[file:missing.png]]

A[fn:1]

#+attr_presenter: :sise cover
[[file:refs.bib]]
#+end_slide

[fn:1] text
"))
                 '("Unknown layout: Nope" "Unknown slide option :color"
                   "Missing image: missing.png"
                   "Footnotes are not supported yet; this one is left out"
                   "Unknown image option :sise")))
  (should-not (ox-ia-presenter-test-lint
               "* A :noexport:\n#+begin_note\n| a |\n#+end_note\n")))

(provide 'ox-ia-presenter-test)
;;; ox-ia-presenter-test.el ends here
