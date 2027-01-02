;;; ox-talk-slides-test.el --- Tests -*- lexical-binding: t; -*-

;;; Commentary:

;; emacs -Q --batch -L . -l test/ox-talk-slides-test.el -f ert-run-tests-batch-and-exit

;;; Code:

(require 'ert)
(require 'ox-talk-slides)

(defconst ox-talk-slides-test-dir
  (file-name-directory (or load-file-name buffer-file-name)))

(defun ox-talk-slides-test-export (org &optional whole notes)
  "Return the string ORG as slides; only the body, unless WHOLE.
Include the speaker notes if NOTES is non-nil."
  (with-temp-buffer
    (setq default-directory (expand-file-name "../sample/" ox-talk-slides-test-dir))
    (insert org)
    (let ((org-inhibit-startup t)) (org-mode))
    (org-export-as 'talk-slides nil nil (not whole)
                   (and notes '(:talk-notes t)))))

(defun ox-talk-slides-test-slide (body &optional line)
  "Export a slide block containing BODY, with LINE after \"#+begin_slide\"."
  (ox-talk-slides-test-export
   (format "#+begin_slide %s\n%s\n#+end_slide\n" (or line "") body)))

(defun ox-talk-slides-test-layout (body &optional line)
  "Return the layout and number of cells for a slide with BODY and LINE."
  (let ((html (ox-talk-slides-test-slide body line)))
    (string-match "data-layout=\"\\([^\"]*\\)\"\\(?: data-cells=\"\\([0-9]+\\)\"\\)?" html)
    (list (match-string 1 html) (match-string 2 html))))

(defun ox-talk-slides-test-sample ()
  "Return the whole page made from the sample."
  (with-current-buffer
      (find-file-noselect (expand-file-name "../sample/sample.org" ox-talk-slides-test-dir))
    (org-export-as 'talk-slides)))

;;; Streams

(ert-deftest ox-talk-slides-streams ()
  (let ((html (ox-talk-slides-test-export "\
#+title: Title
#+author: Me, One, Two
#+begin_note
SECRET
#+end_note
* Reasons
PROSE
** Tagged :noslide:
*** Deep
PROSE
#+begin_slide Bets
- One
#+begin_note
SECRET
#+end_note
#+end_slide
#+begin_note
SECRET $x$ [[file:fig/nietzsche.jpg]]
#+end_note
- PROSE
  #+begin_note
  SECRET
  #+end_note
" t)))
    (should-not (string-search "SECRET" html))
    (should-not (string-search "PROSE" html))
    (should-not (string-search "Tagged" html))
    (should-not (string-search "Deep" html))
    ;; An image or formula in a note leaves no trace either.
    (should (string-search "id=\"talk-images\">{}</script>" html))
    (should-not (string-search "katex.render=" html))
    (should (string-search "<h1>Title</h1>" html))
    (should (string-search "<p class=\"author\">Me</p>\n<p class=\"institute\">One</p>\n<p class=\"institute\">Two</p>" html))
    (should (string-search "<h1>Reasons</h1>" html))
    (should (string-search "<h2>Bets</h2>\n<ul>\n<li>One</li>\n</ul>" html))))

(ert-deftest ox-talk-slides-author-lines ()
  (cl-flet ((lines (text) (mapcar #'ox-talk-text (ox-talk-author-lines text))))
    (should (equal (lines "A") '("A")))
    (should (equal (lines "A, B,C") '("A" "B" "C")))
    (should (equal (lines "A, Jr.; B, C") '("A, Jr." "B, C")))
    (should (equal (lines "A, B\\\\C") '("A" "B" "C"))))
  (let ((html (ox-talk-slides-test-export
               "#+title: T\n#+author: A, B\n#+options: author:nil\n")))
    (should-not (string-search "class=\"institute\"" html)))
  ;; The old line is left out, and the linter says so.
  (with-temp-buffer
    (insert "#+title: T\n#+institute: Old\n")
    (org-mode)
    (should (equal (mapcar #'car (ox-talk-slides-lint-buffer)) '(2)))
    (should-not (string-search "Old" (org-export-as 'talk-slides nil nil t)))))

(ert-deftest ox-talk-slides-sample-is-private-and-complete ()
  (let* ((html (ox-talk-slides-test-sample))
         (body (substring html (string-search "<main" html) (string-search "</main>" html)))
         notes)
    (should (= 49 (cl-count-if (lambda (l) (string-prefix-p "<section" l))
                               (split-string body "\n"))))
    ;; Every line of every note, in the source.
    (with-current-buffer
        (find-file-noselect (expand-file-name "../sample/sample.org" ox-talk-slides-test-dir))
      (org-element-map (org-element-parse-buffer) 'special-block
        (lambda (b)
          (when (ox-talk-block-p b "note")
            (setq notes (append notes
                                (split-string (org-element-interpret-data
                                               (org-element-contents b))
                                              "\n" t " +")))))))
    (should (> (length notes) 20))
    (dolist (line notes) (should-not (string-search line html)))
    (should-not (string-search "so it is handout text" html))))

(ert-deftest ox-talk-slides-page-is-self-contained ()
  (let ((html (ox-talk-slides-test-sample)) (start 0))
    ;; Nothing is fetched: every source is data, and there are no link tags.
    (should-not (string-search "<link" html))
    (should-not (string-search "file:" html))
    ;; KaTeX's script holds such text, so look at the slides alone.
    (should-not (string-match-p "\\(?:src\\|srcset\\)=\""
                                (substring html (string-search "<main" html)
                                           (string-search "</main>" html))))
    (should-not (string-search "@import" html))
    (while (string-match "url(\\([^d)][^)]*\\))" html start)
      (setq start (match-end 0))
      (ert-fail (list "Not inside the page" (match-string 0 html))))
    ;; An image used many times is there once.
    (should (= 5 (1- (length (split-string html "\"data:image/")))))))

(ert-deftest ox-talk-slides-broken-blocks-stop ()
  (should-error (ox-talk-slides-test-export "#+begin_slide\n* H\n#+end_slide\n")
                :type 'user-error))

;;; Notes

(defconst ox-talk-slides-test-notes "\
#+title: T
#+begin_slide S :steps yes
- shown[fn:1]
#+begin_note
- SECRET one[fn:: SECRET inline] \\(x\\)
- SECRET two[fn:2]

| SECRET |

[[file:fig/nietzsche.jpg]]
#+begin_export html
</template></TEMPLATE><p>SECRET</p>
#+end_export
#+end_note
#+end_slide

[fn:1] Public.

[fn:2] SECRET definition.
")

(ert-deftest ox-talk-slides-notes-are-only-in-templates ()
  (let* ((html (ox-talk-slides-test-export ox-talk-slides-test-notes t t))
         (start (string-search "<template class=\"notes\">" html))
         (end (string-search "</template>" html))
         (notes (substring html start end))
         (rest (concat (substring html 0 start) (substring html end))))
    (should (= 6 (1- (length (split-string notes "SECRET")))))
    (should-not (string-search "SECRET" rest))
    ;; The slide has its own footnote only, and the note's items are no steps.
    (should (string-search "<p><sup>1</sup> Public.</p>" rest))
    (should-not (string-search "Public." notes))
    (should-not (string-search "data-step" notes))
    (should (string-search "class=\"math\"" notes))
    (should (string-search "data-image=" notes))
    (should (string-prefix-p "<!DOCTYPE html>\n<!-- PRIVATE" html))
    (should (string-search "(with notes)</title>" html))))

(ert-deftest ox-talk-slides-without-notes ()
  (let ((html (ox-talk-slides-test-export ox-talk-slides-test-notes t)))
    (dolist (text '("SECRET" "class=\"notes\"" "id=\"presenter\"" "PRIVATE" "data-build="
                    "#presenter" "data:image"))
      (should-not (string-search text html)))))

(ert-deftest ox-talk-slides-open ()
  (let (opened usual)
    (cl-letf (((symbol-function 'browse-url-of-file) (lambda (f) (setq usual f))))
      (let ((ox-talk-slides-browser (lambda (url) (setq opened url))))
        (ox-talk-slides--open "/tmp/a b.html")
        (should (equal opened "file:///tmp/a%20b.html"))
        (should-not usual))
      (let ((ox-talk-slides-browser nil)) (ox-talk-slides--open "/tmp/a.html"))
      (should (equal usual "/tmp/a.html"))
      ;; Without the program, the slides still open.
      (setq usual nil)
      (let ((browse-url-chrome-program "/no/such/browser"))
        (should (eq ox-talk-slides-browser #'browse-url-chrome))
        (ox-talk-slides--open "/tmp/a.html"))
      (should (equal usual "/tmp/a.html")))))

(ert-deftest ox-talk-slides-file-names ()
  (let* ((directory (make-temp-file "slides" t))
         (org (expand-file-name "a.org" directory)))
    (unwind-protect
        (progn
          (write-region ox-talk-slides-test-notes nil org nil 'silent)
          (with-current-buffer (find-file-noselect org)
            (cl-flet ((secret-p (file)
                        (with-temp-buffer
                          (insert-file-contents (expand-file-name file directory))
                          (and (search-forward "SECRET" nil t) t))))
              (should (equal (file-name-nondirectory (ox-talk-slides-export-to-html))
                             "a-slides.html"))
              (should-not (secret-p "a-slides.html"))
              (should (equal (file-name-nondirectory (ox-talk-slides-export-with-notes))
                             "a-presenter.html"))
              (should (secret-p "a-presenter.html"))
              (should-not (secret-p "a-slides.html"))
              (let ((ox-talk-slides-suffix "-presenter"))
                (should-error (ox-talk-slides-export-with-notes) :type 'user-error)))
            (kill-buffer)))
      (delete-directory directory t))))

;;; Layouts

(ert-deftest ox-talk-slides-automatic-layouts ()
  (let ((image "[[file:fig/nietzsche.jpg]]"))
    (should (equal (ox-talk-slides-test-layout "- a" "S") '("default" nil)))
    (should (equal (ox-talk-slides-test-layout "- a\n\nb") '("default" nil)))
    (should (equal (ox-talk-slides-test-layout image) '("image" nil)))
    (should (equal (ox-talk-slides-test-layout image ":cells yes") '("image" nil)))
    (should (equal (ox-talk-slides-test-layout image "S") '("default" nil)))
    (should (equal (ox-talk-slides-test-layout "a\n\nb" "S :cells yes")
                   '("title-and-columns" "2")))
    (should (equal (ox-talk-slides-test-layout "a" ":cells yes") '("default" nil)))
    (should (equal (ox-talk-slides-test-layout "a\n\nb" ":cells yes") '("split" "2")))
    (should (equal (ox-talk-slides-test-layout "a\n\nb\n\nc" ":cells yes") '("columns" "3")))
    (should (equal (ox-talk-slides-test-layout "a\n\nb\n\nc\n\nd" ":cells yes")
                   '("grid" "4")))))

(ert-deftest ox-talk-slides-named-layouts ()
  (dolist (name ox-talk-layouts)
    (should (equal (car (ox-talk-slides-test-layout "a\n\nb" (format ":layout %s :cells yes" name)))
                   (downcase name))))
  ;; An unknown one falls back on the rule, and the linter says so.
  (should (equal (ox-talk-slides-test-layout "a" "S :layout Nonsense") '("default" nil)))
  ;; Where the title has no place of its own, it is a cell.
  (should (equal (ox-talk-slides-test-layout "a" "S :layout Split :cells yes") '("split" "2"))))

(ert-deftest ox-talk-slides-headline-layouts ()
  (let ((html (ox-talk-slides-test-export "#+title: T\n* One\n** Two\n")))
    (should (string-search "data-kind=\"title\" data-layout=\"cover\"" html))
    (should (string-search "data-kind=\"section\" data-layout=\"section\"" html))
    (should (string-search "data-kind=\"subsection\" data-layout=\"section\"" html))))

(ert-deftest ox-talk-slides-cells ()
  (let ((html (ox-talk-slides-test-slide
               "#+begin_cell The \"first\"\n- a\n#+end_cell\n\n#+attr_slides: :step yes\n#+begin_cell\nb\n#+end_cell"
               ":cells yes")))
    (should (string-search "<div class=\"cell\">\n<h3>The “first”</h3>\n<ul>" html))
    (should (string-search "<div class=\"cell\" data-step>\n<p>b</p>" html))))

;;; Steps

(ert-deftest ox-talk-slides-steps ()
  (cl-flet ((steps (html) (1- (length (split-string html " data-step")))))
    (should (= 0 (steps (ox-talk-slides-test-slide "- a\n- b"))))
    ;; Each sub-item is a step of its own.
    (should (= 4 (steps (ox-talk-slides-test-slide "- a\n  - b\n  - c\n- d" "S :steps yes"))))
    (should (= 0 (steps (ox-talk-slides-test-slide "- a" "S :steps no"))))
    (should (= 2 (steps (ox-talk-slides-test-slide
                         "#+attr_slides: :steps yes\n- a\n- b\n\nText\n\n1. c"))))
    ;; One list can be left out of a stepped slide.
    (should (= 1 (steps (ox-talk-slides-test-slide
                         "#+attr_slides: :steps no\n- a\n- b\n\nText\n\n1. c" "S :steps yes"))))
    (dolist (element '("Text" "- a\n- b" "| a |" "#+begin_quote\na\n#+end_quote"
                       "[[file:fig/nietzsche.jpg]]" "#+begin_src c\na\n#+end_src"
                       "\\begin{align}\na\n\\end{align}" ": a"
                       "#+begin_cell\na\n#+end_cell"))
      (should (= 1 (steps (ox-talk-slides-test-slide
                           (concat "#+attr_slides: :step yes\n" element))))))))

;;; Text

(ert-deftest ox-talk-slides-titles ()
  (should (string-search "<h2>Pascal’s “bet” &amp; <i>more</i></h2>"
                         (ox-talk-slides-test-slide "a" "Pascal's \"bet\" & /more/"))))

(ert-deftest ox-talk-slides-standard-form ()
  (let ((line "#+ATTR_TYPST: :wrap standard-form\n"))
    (should (string-search "<ol class=\"standard-form\">\n<li>P</li>"
                           (ox-talk-slides-test-slide
                            (concat line "#+ATTR_HTML: :class arg\n1. P\n2. Q"))))
    (should (string-search "<ol class=\"standard-form\">\n<li data-step>P</li>"
                           (ox-talk-slides-test-slide (concat line "1. P\n2. Q")
                                                      "S :steps yes")))
    (should-not (string-search "standard-form"
                               (ox-talk-slides-test-slide (concat line "- P\n- Q"))))
    (should-not (string-search "standard-form" (ox-talk-slides-test-slide "1. P\n2. Q")))))

(ert-deftest ox-talk-slides-table ()
  (let ((html (ox-talk-slides-test-slide "|   | God |\n| a | $+\\infty$ |")))
    (should (string-search "<thead>\n<tr><th></th><th>God</th></tr>\n</thead>" html))
    (should (string-search "<td><span class=\"math\">+\\infty</span></td>" html)))
  (should (string-search "<td style=\"text-align: center\">b</td>"
                         (ox-talk-slides-test-slide "| <l> | <c> |\n| x | y |\n| a | b |"))))

(ert-deftest ox-talk-slides-math ()
  (let ((html (ox-talk-slides-test-slide
               "The \\(n\\)th \\[ a < b \\]\n\n\\begin{align*}\na &= b\n\\end{align*}")))
    (should (string-search "The <span class=\"math\">n</span>th" html))
    (should (string-search "<span class=\"math display\">a &lt; b</span>" html))
    (should (string-search "\\begin{aligned}\na &amp;= b\n\\end{aligned}" html))))

(ert-deftest ox-talk-slides-footnotes ()
  (let ((html (ox-talk-slides-test-export "\
#+bibliography: refs.bib
#+begin_slide S
A[fn:1] b[fn:: Inline] c[fn:1].
#+end_slide
#+begin_slide T
D[fn:1].
#+end_slide

PROSE[fn:2]

[fn:1] Text [cite:@nietzsche1886 25].

[fn:2] PROSE
")))
    (should (string-search "A<sup>1</sup> b<sup>2</sup> c<sup>1</sup>." html))
    (should (string-search "<p><sup>1</sup> Text (Nietzsche 1886, 25).</p>\n<p><sup>2</sup> Inline</p>"
                           html))
    (should (= 2 (1- (length (split-string html "Text (Nietzsche 1886, 25)")))))
    (should-not (string-search "PROSE" html))))

(ert-deftest ox-talk-slides-links-and-citations ()
  (let ((html (ox-talk-slides-test-export "\
#+bibliography: refs.bib
#+begin_slide S
[cite:@nietzsche1886 25] [[https://a.org/?a=1&b=2][A]] [[file:secret.txt][file]] [[*Head][head]]
#+end_slide
")))
    (should (string-search "(Nietzsche 1886, 25)" html))
    (should (string-search "<a href=\"https://a.org/?a=1&amp;b=2\"" html))
    (should-not (string-search "secret.txt" html))
    (should (string-search "file head" html))))

(ert-deftest ox-talk-slides-raw-markup ()
  (let ((html (ox-talk-slides-test-slide
               "#+ia-presenter: ### RAW\n#+begin_export ia-presenter\nRAW\n#+end_export\n#+begin_export html\n<hr>\n#+end_export")))
    (should-not (string-search "RAW" html))
    (should (string-search "<hr>" html)))
  (with-temp-buffer
    (insert "#+begin_slide S\n#+ia-presenter: ### RAW\n#+end_slide\n")
    (org-mode)
    (should (equal (mapcar #'car (ox-talk-slides-lint-buffer)) '(2)))))

;;; Images

(ert-deftest ox-talk-slides-images ()
  (let ((html (ox-talk-slides-test-slide "\
#+caption: The /man/
#+attr_presenter: :size cover :y top :opacity 40% :filter grayscale :alt \"A <b>\"
[[file:fig/nietzsche.jpg]]" "S")))
    (should (string-search "<figure class=\"cover\"><img class=\"picture\" data-image=\"i1\"" html))
    (should (string-search "style=\"object-position: center top; opacity: 40%; filter: grayscale(1);\"" html))
    (should (string-search "<figcaption>The <i>man</i></figcaption>" html))
    (should-not (string-search "Figure 1" html)))
  ;; A background is not a cell.
  (should (equal (ox-talk-slides-test-layout
                  "#+attr_presenter: :background true\n[[file:fig/nietzsche.jpg]]\n\na\n\nb"
                  ":cells yes")
                 '("split" "2")))
  ;; A missing image is left out, and does not stop the export.
  (should-not (string-search "<img" (ox-talk-slides-test-slide "[[file:no.png]]" "S")))
  ;; An option cannot break out of the style.
  (should-not (string-search "evil" (ox-talk-slides-test-slide
                                     "#+attr_presenter: :y \"top;\\\" evil\"\n[[file:fig/nietzsche.jpg]]"))))

(ert-deftest ox-talk-slides-large-images-shrink ()
  (unless (or (executable-find "sips") (executable-find "magick"))
    (ert-skip "Needs sips or ImageMagick"))
  (let ((file (expand-file-name "../sample/fig/aquinas.jpg" ox-talk-slides-test-dir)))
    (should (< (length (ox-talk-slides--file-data file))
               (file-attribute-size (file-attributes file))))))

(ert-deftest ox-talk-slides-math-only-when-needed ()
  (should (< (length (ox-talk-slides-test-export "#+begin_slide S\na\n#+end_slide\n" t))
             50000)))

;;; Themes

(defmacro ox-talk-slides-test-with-themes (&rest body)
  "Run BODY with an empty folder for the user's themes."
  (declare (indent 0))
  `(let ((ox-talk-slides-theme-directory (file-name-as-directory (make-temp-file "themes" t))))
     (unwind-protect (progn ,@body)
       (delete-directory ox-talk-slides-theme-directory t))))

(defun ox-talk-slides-test-themed (line)
  "Return the theme's style element in slides whose file begins with LINE."
  (let ((html (ox-talk-slides-test-export
               (concat line "\n#+begin_slide S\na\n#+end_slide\n") t)))
    (string-match "<style id=\"theme\">\n\\(\\(?:.\\|\n\\)*?\\)</style>" html)
    (match-string 1 html)))

(ert-deftest ox-talk-slides-themes ()
  (ox-talk-slides-test-with-themes
    (should (string= (ox-talk-slides-test-themed "") ox-talk-slides-light-css))
    (should (string-suffix-p ox-talk-slides-dark-css
                             (ox-talk-slides-test-themed "#+slide_theme: dark")))
    (let ((ox-talk-slides-theme "dark"))
      (should (string-suffix-p ox-talk-slides-dark-css (ox-talk-slides-test-themed "")))
      (should (string= (ox-talk-slides-test-themed "#+slide_theme: light")
                       ox-talk-slides-light-css)))
    (should-error (ox-talk-slides-test-themed "#+slide_theme: nope") :type 'user-error)))

(ert-deftest ox-talk-slides-own-theme ()
  (ox-talk-slides-test-with-themes
    (let ((file (ox-talk-slides-copy-theme "dark" "mine")))
      (should (string= ox-talk-slides-dark-css (ox-talk-slides--theme-text "mine")))
      (should-error (ox-talk-slides-copy-theme "dark" "mine") :type 'user-error)
      (should-error (ox-talk-slides-copy-theme "dark" "../mine") :type 'user-error)
      (copy-file (expand-file-name "../sample/fig/nietzsche.jpg" ox-talk-slides-test-dir)
                 (expand-file-name "a b.jpg" ox-talk-slides-theme-directory))
      (write-region "\
.slide { background: url(\"a b.jpg\"); }
i { background: url(missing.png) } b { background: url('data:x') }
/* </style> */" nil file nil 'silent)
      (let ((css (ox-talk-slides-test-themed "#+slide_theme: mine")))
        ;; The light theme comes first, for whatever this one does not set.
        (should (string-prefix-p ox-talk-slides-light-css css))
        (should (string-search "url(data:image/jpeg;base64,/9j/" css))
        (should-not (string-search "a b.jpg" css))
        (should-not (string-search "missing.png" css))
        (should (string-search "url('data:x')" css))
        (should (string-search "<\\/style> */" css)))
      ;; A file beside the lecture, or anywhere.
      (should (string-search "a b.jpg" (ox-talk-slides--theme-text file))))))

(ert-deftest ox-talk-slides-themes-have-the-same-settings ()
  "The dark theme differs from the light one only in its colors."
  (cl-flet ((settings (css)
              (let ((start 0) found)
                (while (string-match "^  \\(--[-a-z]+\\): \\([^;]*\\);" css start)
                  (push (cons (match-string 1 css) (match-string 2 css)) found)
                  (setq start (match-end 0)))
                (nreverse found)))
            (other (css) (replace-regexp-in-string
                          "/\\* Colors \\*/\\(?:.\\|\n\\)*/\\* Spacing"
                          "" (substring css (string-search ":root" css)))))
    (let ((light (settings ox-talk-slides-light-css)))
      (should (> (length light) 25))
      (should (equal (mapcar #'car light)
                     (mapcar #'car (settings ox-talk-slides-dark-css))))
      ;; Every setting is used, or is used by another.
      (dolist (setting light)
        (should (string-search (format "var(%s" (car setting))
                               (concat ox-talk-slides-base-css
                                       ox-talk-slides-structure-css)))))
    (should (string= (other ox-talk-slides-light-css)
                     (other ox-talk-slides-dark-css)))))

;;; Slides with too much on them

(ert-deftest ox-talk-slides-check-finds-lines ()
  (unless (ignore-errors (ox-talk-slides--chrome)) (ert-skip "Needs Chrome"))
  (let ((directory (make-temp-file "slides" t)))
    (unwind-protect
        (let ((long (mapconcat #'identity (make-list 20 "- a") "\n")))
          (write-region (format "#+begin_slide In\n%s\n#+end_slide\n" long)
                        nil (expand-file-name "in.org" directory) nil 'silent)
          (with-temp-buffer
            (setq default-directory (file-name-as-directory directory))
            (insert "#+title: T\n#+macro: m a\\\\\\\\b\\\\\\\\c\n\n{{{m}}}\n\n"
                    "* COMMENT Gone\n* Here\n\n#+include: \"in.org\"\n\n"
                    "#+begin_slide Fits\n- a\n#+end_slide\n\n"
                    "#+begin_slide Écrit\n#+begin_note\nSECRET\n#+end_note\n" long "\n#+end_slide\n\n"
                    "#+begin_slide Wide\n: " (make-string 200 ?x) "\n#+end_slide\n")
            (org-mode)
            (let ((problems (ox-talk-slides-check)))
              (should (equal (mapcar #'car problems) '(9 15 41)))
              (should (string-prefix-p "Slide 5 (Écrit) runs off the slide by "
                                       (nth 2 (nth 1 problems)))))))
      (delete-directory directory t))))

(ert-deftest ox-talk-slides-sample-fits ()
  (unless (ignore-errors (ox-talk-slides--chrome)) (ert-skip "Needs Chrome"))
  (with-current-buffer
      (find-file-noselect (expand-file-name "../sample/sample.org" ox-talk-slides-test-dir))
    (dolist (ox-talk-slides-theme '("light" "dark"))
      (should-not (cddr (ox-talk-slides--check-buffer))))))

(ert-deftest ox-talk-slides-check-leaves-nothing-in-exports ()
  (let ((html (ox-talk-slides-test-export "#+begin_slide S\na\n#+end_slide\n" t)))
    (should-not (string-search "data-line" html))
    (should-not (string-search "talk-report" html))))

;;; Packed files

(ert-deftest ox-talk-slides-assets-are-current ()
  "If this fails, run slides/build.el; see its commentary."
  (load (expand-file-name "../slides/build.el" ox-talk-slides-test-dir) nil t)
  (should (string= (ox-talk-slides-build-contents)
                   (with-temp-buffer
                     (insert-file-contents
                      (expand-file-name "../ox-talk-slides-assets.el"
                                        ox-talk-slides-test-dir))
                     (buffer-string)))))

(provide 'ox-talk-slides-test)
;;; ox-talk-slides-test.el ends here
