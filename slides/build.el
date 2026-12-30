;;; build.el --- Pack the slide files into a Lisp file -*- lexical-binding: t; no-byte-compile: t; -*-

;;; Commentary:

;; emacs -Q --batch -l slides/build.el -f ox-talk-slides-build
;;
;; Only .el files are copied to `user-lisp', so the style sheets, the script,
;; and KaTeX are kept as strings in ox-talk-slides-assets.el.  Run this after
;; changing anything in slides/.

;;; Code:

(defconst ox-talk-slides-build-directory
  (file-name-directory (or load-file-name buffer-file-name)))

(defun ox-talk-slides-build--text (name)
  "Return the text of file NAME in slides/."
  (with-temp-buffer
    (let ((coding-system-for-read 'utf-8-unix))
      (insert-file-contents (expand-file-name name ox-talk-slides-build-directory)))
    (buffer-string)))

(defun ox-talk-slides-build--katex-css ()
  "Return KaTeX's style sheet with its fonts inside."
  (replace-regexp-in-string
   "src:url(\\(fonts/[^)]*\\.woff2\\)) format(\"woff2\")[^}]*"
   (lambda (match)
     (let ((font (save-match-data
                   (string-match "(\\([^)]*\\))" match)
                   (match-string 1 match))))
       (format "src:url(data:font/woff2;base64,%s) format(\"woff2\")"
               (with-temp-buffer
                 (set-buffer-multibyte nil)
                 (insert-file-contents-literally
                  (expand-file-name (concat "katex/" font) ox-talk-slides-build-directory))
                 (base64-encode-region (point-min) (point-max) t)
                 (buffer-string)))))
   (ox-talk-slides-build--text "katex/katex.min.css") t t))

(defun ox-talk-slides-build-contents ()
  "Return the text of ox-talk-slides-assets.el."
  (let ((print-escape-newlines nil) print-length print-level)
    (concat
     ";;; ox-talk-slides-assets.el --- Style, script, and math for slides -*- lexical-binding: t; -*-\n\n"
     ";;; Commentary:\n\n"
     ";; Made by slides/build.el; do not edit.  It includes KaTeX (MIT license,\n"
     ";; Copyright (c) 2013-2020 Khan Academy and other contributors).\n\n"
     ";;; Code:\n\n"
     (mapconcat
      (lambda (item)
        (format "(defconst ox-talk-slides-%s %s\n  %S)\n\n"
                (nth 0 item) (prin1-to-string (nth 2 item)) (nth 1 item)))
      `(("structure-css" "Style sheet for layouts, steps, and printing."
         ,(ox-talk-slides-build--text "structure.css"))
        ("base-css" "Style sheet shared by the themes."
         ,(ox-talk-slides-build--text "base.css"))
        ("light-css" "The light theme." ,(ox-talk-slides-build--text "light.css"))
        ("dark-css" "The dark theme." ,(ox-talk-slides-build--text "dark.css"))
        ("script" "Script that shows the slides." ,(ox-talk-slides-build--text "slides.js"))
        ("check-script" "Script that measures the slides."
         ,(ox-talk-slides-build--text "check.js"))
        ("presenter-css" "Style sheet for the presenter window."
         ,(ox-talk-slides-build--text "presenter.css"))
        ("presenter-script" "Script for the presenter window."
         ,(ox-talk-slides-build--text "presenter.js"))
        ("katex-css" "KaTeX's style sheet, with its fonts."
         ,(ox-talk-slides-build--katex-css))
        ("katex-script" "KaTeX." ,(ox-talk-slides-build--text "katex/katex.min.js")))
      "")
     "(provide 'ox-talk-slides-assets)\n;;; ox-talk-slides-assets.el ends here\n")))

(defun ox-talk-slides-build ()
  "Write ox-talk-slides-assets.el."
  (let ((coding-system-for-write 'utf-8-unix))
    (write-region (ox-talk-slides-build-contents) nil
                  (expand-file-name "../ox-talk-slides-assets.el"
                                    ox-talk-slides-build-directory))))

;;; build.el ends here
