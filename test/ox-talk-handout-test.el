;;; ox-talk-handout-test.el --- Tests -*- lexical-binding: t; -*-

;;; Commentary:

;; emacs -Q --batch -L . -L ../ox-rlr-typst -l test/ox-talk-handout-test.el \
;;   -f ert-run-tests-batch-and-exit
;;
;; The tests that make a PDF are skipped if typst or pdftotext is missing.

;;; Code:

(require 'ert)
(require 'ox-talk-handout)

(defconst ox-talk-handout-test-dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defun ox-talk-handout-test-export (org &optional whole)
  "Return the string ORG as Typst; only the body, unless WHOLE."
  (with-temp-buffer
    (setq default-directory (expand-file-name "fixtures/" ox-talk-handout-test-dir))
    (insert org)
    (let ((org-inhibit-startup t)) (org-mode))
    (string-trim (org-export-as 'talk-handout-typst nil nil (not whole)))))

(defun ox-talk-handout-test-pdf (org)
  "Compile the string ORG and return the text of the PDF."
  (unless (and (executable-find "typst") (executable-find "pdftotext"))
    (ert-skip "Needs typst and pdftotext"))
  (let* ((directory (make-temp-file "handout" t))
         (file (expand-file-name "a.typ" directory)))
    (unwind-protect
        (progn
          (write-region (ox-talk-handout-test-export org t) nil file nil 'silent)
          (with-temp-buffer
            (call-process "pdftotext" nil t nil "-layout"
                          (ox-talk-handout--compile file) "-")
            (buffer-string)))
      (delete-directory directory t))))

(ert-deftest ox-talk-handout-streams ()
  (should (equal (ox-talk-handout-test-export "\
* Reasons :noslide:
Prose.
#+begin_slide Bets
- One
#+begin_note
SECRET
#+end_note
#+end_slide
#+begin_note
SECRET
#+end_note
- item
  #+begin_note
  SECRET
  #+end_note
")
                 "\
= Reasons

Prose.
#handout-slide(title: [Bets])[
- One
]
- item")))

(ert-deftest ox-talk-handout-slide-styles ()
  (let ((slide "#+begin_slide T %s\nBody\n#+end_slide\nEnd\n"))
    (should (equal (ox-talk-handout-test-export (format slide ":handout no")) "End"))
    (should (equal (ox-talk-handout-test-export (format slide ":handout plain"))
                   "#parbreak()\n#strong[T]\n\nBody\n#parbreak()\nEnd"))
    (should (equal (ox-talk-handout-test-export
                    (concat "#+handout_slides: no\n" (format slide ""))) "End"))
    (should (string-match-p "handout-slide"
                            (ox-talk-handout-test-export
                             (concat "#+handout_slides: no\n"
                                     (format slide ":handout boxed")))))
    (should-error (ox-talk-handout-test-export (format slide ":handout maybe"))
                  :type 'user-error)))

(ert-deftest ox-talk-handout-repeated-title ()
  (should-not (string-match-p
               "title:" (ox-talk-handout-test-export
                         "** Same :noslide:\n#+begin_slide Same\nx\n#+end_slide\n"))))

(ert-deftest ox-talk-handout-presenter-only-slide ()
  (should (equal (ox-talk-handout-test-export
                  "#+begin_slide Raw\n#+begin_export ia-presenter\nx\n#+end_export\n#+end_slide\nEnd\n")
                 "End"))
  (should (string-match-p "Big idea" (ox-talk-handout-test-export
                                      "#+begin_slide Big idea\n#+end_slide\n"))))

(ert-deftest ox-talk-handout-broken-blocks-stop ()
  (dolist (org '("#+begin_note\n* H\nSECRET\n#+end_note\n"
                 "#+begin_note\nSECRET\n"
                 "#+begin_notes\nSECRET\n#+end_notes\n"))
    (should-error (ox-talk-handout-test-export org) :type 'user-error))
  (should (ox-talk-handout-test-export
           "#+begin_example\n#+begin_notes\n#+end_notes\n#+end_example\n")))

(ert-deftest ox-talk-handout-missing-image ()
  (should (equal (ox-talk-handout-test-export "[[file:nowhere.png]]\n\nEnd\n") "End")))

(ert-deftest ox-talk-handout-slide-table-header ()
  (let ((table "| a | b |\n| c | d |\n"))
    (should (string-match-p "table.header"
                            (ox-talk-handout-test-export
                             (concat "#+begin_slide\n" table "#+end_slide\n"))))
    (should-not (string-match-p "table.header" (ox-talk-handout-test-export table)))))

(ert-deftest ox-talk-handout-pdf-text ()
  "Characters that mean something to Typst are printed as they are."
  (let ((text (ox-talk-handout-test-pdf "\
#+title: Title
#+institute: Philosophy\\\\Oklahoma
#+begin_slide A [half-open) range
Costs $2, a <b> c, x ~ y, [0, 1), http//x
| - 20 | + 5 |
| = 3  | 1. x |
#+end_slide
Text.[fn:1]

[fn:1] A note with ] in it.
")))
    (dolist (string '("Philosophy\n" "Oklahoma\n" "A [half-open) range"
                      "Costs $2, a <b> c, x ~ y, [0, 1), http//x"
                      "- 20" "+ 5" "1. x" "A note with ] in it."))
      (should (string-search string text)))
    (should (string-match-p "= ?3" text))))

(ert-deftest ox-talk-handout-pdf-columns ()
  (should (string-match-p "Left +.*Right"
                          (ox-talk-handout-test-pdf "\
#+begin_slide T :layout Title-and-Columns :cells yes
- Left

#+begin_cell
- Right
#+end_cell
#+end_slide
"))))

(ert-deftest ox-talk-handout-pdf-citations ()
  (let* ((org "#+bibliography: refs.bib\nText [cite:@pascal1670 233].\n")
         (key (with-temp-buffer
                (insert-file-contents
                 (expand-file-name "fixtures/refs.bib" ox-talk-handout-test-dir))
                (re-search-forward "@[a-z]+{\\([^,]+\\),")
                (match-string 1)))
         (org (string-replace "pascal1670" key org))
         (plain (ox-talk-handout-test-pdf org))
         (printed (ox-talk-handout-test-pdf
                   (concat org "\n#+print_bibliography:\n"))))
    (should (string-match-p "(Pascal 1670, 233)" plain))
    (should-not (string-match-p "Bibliography\\|Blaise" plain))
    (should (string-match-p "Blaise" printed))
    (should (string-match-p "nokey\\?" (ox-talk-handout-test-pdf "See [cite:@nokey].\n")))))

(ert-deftest ox-talk-handout-odd-citation-key ()
  (let ((file (make-temp-file "refs" nil ".bib"
                              "@book{:2010aa, author = {Doe, Jane}, title = {{T}}, year = {2010}}")))
    (unwind-protect
        (should (string-search "(Doe 2010)"
                               (ox-talk-handout-test-pdf
                                (format "#+bibliography: %s\nx [cite:@:2010aa]\n" file))))
      (delete-file file))))

(ert-deftest ox-talk-handout-sample-has-no-notes ()
  "Every note in the sample lecture stays out of the handout."
  (let* ((file (expand-file-name "../sample-lecture/pascal-wager.org"
                                 ox-talk-handout-test-dir))
         (org (with-temp-buffer (insert-file-contents file) (buffer-string)))
         (default-directory (file-name-directory file))
         (out (ox-talk-handout-test-export org))
         (start 0) (count 0))
    (while (string-match "#\\+begin_note\n\\(\\(?:.*\n\\)*?\\)#\\+end_note" org start)
      (setq start (match-end 0))
      (dolist (line (split-string (match-string 1 org) "\n" t "[- ]+"))
        (setq count (1+ count))
        (should-not (string-search (substring line 0 (min 30 (length line))) out))))
    (should (> count 10))
    (should (string-search "Night of Fire" out))))

(provide 'ox-talk-handout-test)
;;; ox-talk-handout-test.el ends here
