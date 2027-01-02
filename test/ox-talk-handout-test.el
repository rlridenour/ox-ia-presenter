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
  (should (equal (ox-talk-handout-test-export
                  "#+handout_images: yes\n[[file:nowhere.png]]\n\nEnd\n") "End")))

(ert-deftest ox-talk-handout-images-are-chosen ()
  (let* ((image "[[file:../../sample/fig/diogenes.jpeg]]\n")
         (yes "#+attr_handout: :image yes\n")
         (has (lambda (org) (and (string-search "handout-image(" (ox-talk-handout-test-export org))
                                 t))))
    ;; Left out by default, wherever they are, with whatever held only them.
    (dolist (org (list image
                       (concat "#+caption: Pascal\n" image)
                       (concat "#+begin_slide Pascal\n" image "#+end_slide\n")
                       (concat "#+begin_slide Pascal\n#+begin_cell\n" image
                               "#+end_cell\n#+end_slide\n")
                       (concat "- " image)
                       (concat "[[https://example.com][file:x.png]]\n")))
      (should (equal (ox-talk-handout-test-export (concat org "\nEnd\n")) "End")))
    (should (equal (ox-talk-handout-test-export
                    (concat "#+begin_slide Bets :cells yes\n- One\n\n" image "#+end_slide\n"))
                   "#handout-slide(title: [Bets])[\n- One\n]"))
    ;; Included by a line above the image or its slide, or for the whole file.
    (should (funcall has (concat yes image)))
    (should (funcall has (concat "#+attr_handout: :image\n" image)))
    (should (funcall has (concat "#+caption: Pascal\n#+attr_typst: :width 50%\n" yes image)))
    (should (funcall has (concat yes "#+begin_slide P\n" image "#+end_slide\n")))
    (should (funcall has (concat "#+handout_images: yes\n" image)))
    (should-not (funcall has (concat "#+handout_images: yes\n#+attr_handout: :image no\n"
                                     image "\nEnd\n")))
    ;; Only the chosen one.
    (should (= 1 (cl-count-if (lambda (l) (string-search "handout-image(" l))
                              (split-string (ox-talk-handout-test-export
                                             (concat yes image "\n" image)) "\n"))))
    (let ((ox-talk-handout-images t)) (should (funcall has image)))
    (dolist (line '(":images yes" ":image maybe"))
      (should-error (funcall has (format "#+attr_handout: %s\n%s" line image))
                    :type 'user-error))))

(ert-deftest ox-talk-handout-image-line-is-not-on-slides ()
  (let ((slide "#+begin_slide P\n%s[[file:../../sample/fig/diogenes.jpeg]]\n#+end_slide\n"))
    (cl-flet ((export (org) (with-temp-buffer
                              (setq default-directory
                                    (expand-file-name "fixtures/" ox-talk-handout-test-dir))
                              (insert org)
                              (let ((org-inhibit-startup t)) (org-mode))
                              (org-export-as 'ia-presenter))))
      (should (equal (export (format slide ""))
                     (export (format slide "#+attr_handout: :image yes\n")))))))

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
#+author: Me, Philosophy, Oklahoma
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
  "Every note in the sample presentation stays out of the handout."
  (let* ((file (expand-file-name "../sample/sample.org"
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
    (should (string-search "so it is handout text" out))))

;;; HTML

(ert-deftest ox-talk-handout-cell-heading ()
  (let ((org "#+begin_slide :cells yes\n#+begin_cell The 'first'\n- a\n#+end_cell\n\n- b\n#+end_slide\n"))
    (should (string-search "#strong[The 'first']\n\n- a"
                           (ox-talk-handout-test-export org)))
    (should (string-search "<strong>The ‘first’</strong>"
                           (ox-talk-handout-test-html org)))))

(defun ox-talk-handout-test-html (org &optional canvas)
  "Return the string ORG as the body of an HTML handout, for CANVAS or not."
  (with-temp-buffer
    (setq default-directory (expand-file-name "fixtures/" ox-talk-handout-test-dir))
    (insert org)
    (let ((org-inhibit-startup t)) (org-mode))
    (if canvas (ox-talk-handout--canvas-html)
      (org-export-as 'talk-handout-html nil nil t))))

(defconst ox-talk-handout-test-lecture "\
#+title: Title
* Reasons
Prose.
#+begin_slide Pascal's \"bet\" :cells yes
- One

- Two
#+begin_note
SECRET
#+end_note

| a | b |
| c | d |
#+end_slide
#+begin_note
SECRET
#+end_note
- item
  #+begin_note
  SECRET
  #+end_note
")

(ert-deftest ox-talk-handout-html-streams ()
  (dolist (canvas '(nil t))
    (let ((html (ox-talk-handout-test-html ox-talk-handout-test-lecture canvas)))
      (should-not (string-search "SECRET" html))
      (should (string-search "Prose." html))
      (should (string-search "border: 1px solid" html))
      (should (string-search "<strong>Pascal’s “bet”</strong>" html))
      (should (string-search "display: flex" html))
      (should (string-search "<th " html))))
  (should-error (ox-talk-handout-test-html "#+begin_note\nSECRET\n") :type 'user-error)
  (should-not (string-search "Body" (ox-talk-handout-test-html
                                     "#+begin_slide T :handout no\nBody\n#+end_slide\nEnd\n"))))

(ert-deftest ox-talk-handout-canvas-keeps-styles ()
  "Only use CSS that Canvas keeps (its canvas_sanitize.rb, December 2026)."
  (let ((allowed '("border" "border-radius" "border-bottom" "border-collapse" "display"
                   "flex" "flex-wrap" "gap" "height" "list-style" "margin"
                   "margin-bottom" "max-height" "max-width"
                   "min-width" "padding" "padding-bottom" "text-align" "width")))
    (pcase-dolist (`(,_ . ,css) ox-talk-handout-html-styles)
      (dolist (declaration (split-string css ";" t "[ \n]+"))
        (should (member (car (split-string declaration ":")) allowed))))))

(ert-deftest ox-talk-handout-html-standard-form ()
  (let ((list "1. P\n   1. sub\n   2. sub\n2. Q\n3. R\n"))
    (dolist (canvas '(nil t))
      (let ((html (ox-talk-handout-test-html
                   (concat "#+attr_typst: :wrap standard-form\n" list) canvas)))
        (should (string-match-p "<ol style=\"width: fit-content" html))
        (should (string-match-p "<li>P" html))
        (should (string-match-p "<li style=\"border-bottom[^>]*>Q" html))
        (should (string-match-p "<li style=\"list-style: none;\">R" html))
        (should (= 2 (1- (length (split-string html "<li style")))))))
    (should-not (string-search "<li style" (ox-talk-handout-test-html list)))))

(ert-deftest ox-talk-handout-html-math ()
  (let ((org "A \\(x < y\\) and $z$.\n\\begin{align*}\na &= b\n\\end{align*}\n"))
    (let ((html (ox-talk-handout-test-html org)))
      (should (string-search "\\(x &lt; y\\) and \\(z\\)" html))
      (should (string-search "\\[\\begin{aligned}" html)))
    (let ((html (ox-talk-handout-test-html org t)))
      (should (string-search "src=\"/equation_images/x%2520%253C%2520y?scale=1\"" html))
      (should (string-search "data-equation-content=\"x &lt; y\"" html))
      (should (string-search "\\displaystyle \\begin{aligned} a &amp;= b" html))
      (should-not (string-search "\\(" html)))))

(ert-deftest ox-talk-handout-html-images ()
  (let ((org "#+caption: Pascal\n#+attr_handout: :image yes\n[[file:../../sample/fig/diogenes.jpeg]]\n"))
    (let ((html (ox-talk-handout-test-html org)))
      (should (string-search "alt=\"Pascal\"" html))
      (should (string-search "max-width: 100%" html)))
    (let ((html (ox-talk-handout-test-html org t)))
      (should (string-search "Image to add: diogenes.jpeg" html))
      (should-not (string-search "<img" html))))
  (let ((org "#+begin_slide Pascal\n[[file:../../sample/fig/diogenes.jpeg]]\n#+end_slide\nEnd\n"))
    (dolist (canvas '(nil t))
      (let ((html (ox-talk-handout-test-html org canvas)))
        (should (string-search "End" html))
        (should-not (string-match-p "<img\\|class=\"slide\"\\|Image to add\\|jpeg" html))))))

(ert-deftest ox-talk-handout-html-citations ()
  (let ((org "#+bibliography: refs.bib\nText [cite:@pascal1670 233].\n"))
    (should (string-search "(Pascal 1670, 233)" (ox-talk-handout-test-html org)))
    (should-not (string-search "Pensées" (ox-talk-handout-test-html org)))
    (should (string-search "Pensées" (ox-talk-handout-test-html
                                      (concat org "\n#+print_bibliography:\n"))))))

(ert-deftest ox-talk-handout-html-ids ()
  (let ((html (ox-talk-handout-test-html "* One\n* Two\nSee [[*One][one]].\n" t)))
    (should (string-match "href=\"#\\(org[0-9a-f]+\\)\"" html))
    (should (string-search (format "<h2 id=\"%s\"" (match-string 1 html)) html))
    (should (string-search "<h2>Two" html))))

(ert-deftest ox-talk-handout-canvas-upload ()
  "The real upload command sends the handout; nothing goes to Canvas here."
  (let ((elisp (expand-file-name "../../rlr-canvas/elisp" ox-talk-handout-test-dir))
        sent)
    (skip-unless (file-exists-p (expand-file-name "canvas-page.el" elisp)))
    (let ((load-path (cons elisp load-path)))
      (require 'canvas-page)
      (cl-letf (((symbol-function 'canvas-api-request)
                 (lambda (method _path &optional params &rest _)
                   (when (equal method "PUT") (setq sent params))
                   nil))
                ((symbol-function 'canvas-api-read-course-id) (lambda (&rest _) 1))
                ((symbol-function 'canvas-api-domain) (lambda (&rest _) "example.com")))
        (with-temp-buffer
          (insert ox-talk-handout-test-lecture)
          (let ((org-inhibit-startup t)) (org-mode))
          (ox-talk-handout-upload-to-canvas))))
    (let ((page (cdr (assoc "wiki_page" sent))))
      (should (equal (cdr (assoc "title" page)) "Title"))
      (should (equal (cdr (assoc "published" page)) "false"))
      (should (string-search "Prose." (cdr (assoc "body" page))))
      (should-not (string-search "SECRET" (cdr (assoc "body" page)))))))

(provide 'ox-talk-handout-test)
;;; ox-talk-handout-test.el ends here
