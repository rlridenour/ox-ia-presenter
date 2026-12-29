;;; ox-talk-handout.el --- Export Org lectures as handouts -*- lexical-binding: t; -*-

;; Author: Randy Ridenour
;; Package-Requires: ((emacs "29.1") (org "9.7"))
;; Keywords: outlines, text

;;; Commentary:

;; Makes a printed handout from the same Org file that `ox-ia-presenter'
;; turns into a presentation.  The handout has the headlines, the text
;; outside blocks, and the slides, each in a box.  Speaker notes are removed
;; before anything is converted.
;;
;; The conversion to Typst is done by `ox-rlr-typst'.  This file prepares the
;; document, adds a page design, and handles slides, images, and citations.
;;
;; The slides can be boxed, plain, or left out: see `ox-talk-handout-slides'.
;; A single slide can differ: "#+begin_slide The answer :handout no".

;;; Code:

(require 'cl-lib)
(require 'oc)
(require 'ox)
(require 'ox-rlr-typst)
(require 'ox-talk-core)

(defgroup ox-talk-handout nil
  "Export Org lectures as handouts."
  :tag "Org Export Handout"
  :group 'org-export)

(defcustom ox-talk-handout-slides "boxed"
  "How slides appear in a handout.
A line \"#+handout_slides:\" overrides this for one file, and the option
\":handout\" on a \"#+begin_slide\" line overrides both for one slide."
  :type '(choice (const :tag "In a box" "boxed")
                 (const :tag "As ordinary text" "plain")
                 (const :tag "Left out" "no")))

(defcustom ox-talk-handout-bibliography-style "chicago-author-date"
  "Typst citation style, or the absolute name of a CSL file."
  :type 'string)

(defcustom ox-talk-handout-suffix "-handout"
  "Text added to the Org file's name to make the handout's name."
  :type 'string)

(defcustom ox-talk-handout-typst-template "\
#let handout-image-height = 2.5in

#set page(paper: \"us-letter\", margin: 1in, numbering: \"1\")
#set text(font: \"Libertinus Serif\", size: 11pt)
#set par(justify: true, leading: 0.65em)
#set list(indent: 1em, body-indent: 0.5em)
#set enum(indent: 1em, body-indent: 0.5em)
#show heading: set block(above: 1.6em, below: 0.9em)
#show math.equation: set text(font: \"Libertinus Math\")
#show link: set text(fill: rgb(\"#1a4b8c\"))

#let handout-title(title: none, subtitle: none, author: none, institute: none, date: none) = {
  set align(center)
  set par(justify: false)
  if title != none { block(below: 0.8em, text(size: 1.5em, weight: \"bold\", title)) }
  if subtitle != none { block(below: 1.1em, text(size: 1.15em, subtitle)) }
  if author != none { block(below: 0.65em, author) }
  for item in (institute, date) {
    if item != none { block(below: 0.65em, text(size: 0.9em, fill: luma(60), item)) }
  }
  block(above: 1.2em, below: 1.5em, line(length: 100%, stroke: 0.5pt))
}

// A slide in a box.  It stays on one page unless it is very long.
#let handout-slide(title: none, body) = layout(size => {
  let content = {
    set par(justify: false)
    if title != none {
      block(below: 0.6em, strong(title))
      block(above: 0.6em, below: 0.9em, line(length: 100%, stroke: 0.3pt + luma(180)))
    }
    body
  }
  let box = block.with(
    width: 100%, above: 1.2em, below: 1.2em,
    inset: (x: 1em, y: 0.8em), radius: 2pt, stroke: 0.5pt + luma(150),
  )
  let height = measure(width: size.width, box(content)).height
  box(breakable: height > 8.5in, content)
})

// A slide's columns, side by side.
#let handout-cells(..cells) = {
  let count = cells.pos().len()
  grid(
    columns: (1fr,) * if count == 4 { 2 } else { calc.min(count, 3) },
    gutter: 1em,
    ..cells,
  )
}

// An image no larger than its natural size, the text width, or the limit.
#let handout-image(path, ..options) = align(center, if options.named().len() > 0 {
  image(path, ..options)
} else {
  layout(size => {
    let natural = measure(image(path))
    image(path, width: calc.min(
      size.width, natural.width,
      handout-image-height * (natural.width / natural.height),
    ))
  })
})
"
  "Typst code placed at the start of every PDF handout.
It must define handout-title, handout-slide, handout-cells, and
handout-image.  To change a detail in one lecture, use \"#+typst:\" lines instead."
  :type 'string)

;;; Preparing the document, for any output format

(defun ox-talk-handout--check-structure (info _backend)
  "Stop the export if speaker notes might be printed or slides lost.
Return INFO."
  (let ((problems (ox-talk-structure-problems))
        (case-fold-search t))
    (org-with-wide-buffer
     (goto-char (point-min))
     (while (re-search-forward "^[ \t]*#\\+begin_\\(notes\\|slides\\)\\_>" nil t)
       (let ((name (match-string-no-properties 1)))
         (when (eq (org-element-type (save-match-data (org-element-at-point)))
                   'special-block)
           (push (cons (line-number-at-pos)
                       (format "Unknown block %s; write #+begin_%s"
                               name (substring name 0 -1)))
                 problems)))))
    (when problems
      (user-error "Export stopped (lines counted after includes):\n%s"
                  (mapconcat (lambda (p) (format "line %d: %s" (car p) (cdr p)))
                             (sort problems (lambda (a b) (< (car a) (car b))))
                             "\n"))))
  info)

(defun ox-talk-handout--style (value source)
  "Return VALUE, a way to show slides, as \"boxed\", \"plain\", or \"no\".
SOURCE says where it came from, for the error message."
  (pcase (downcase (string-trim (format "%s" value)))
    ((or "boxed" "box" "yes" "t") "boxed")
    ("plain" "plain")
    ((or "no" "none" "nil") "no")
    (_ (user-error "%s should be boxed, plain, or no; not %s" source value))))

(defun ox-talk-handout--text (data)
  "Return DATA, a list of Org objects, as a plain string."
  (string-trim (substring-no-properties (org-element-interpret-data data))))

(defun ox-talk-handout--add-header-rule (table)
  "Mark the first row of TABLE as its header, as on the slide."
  (let ((rows (org-element-contents table)))
    (when (and (eq (org-element-property :type table) 'org)
               (cdr rows)
               (not (seq-some (lambda (r) (eq (org-element-property :type r) 'rule))
                              rows)))
      (org-element-insert-before
       (org-element-create 'table-row (list :type 'rule)) (cadr rows)))))

(defun ox-talk-handout--prepare (tree _backend info)
  "Remove the notes from TREE and prepare its slide blocks.
Each slide block gets the properties :talk-style, :talk-cells if it has
columns, and :talk-title unless it only repeats the headline above it.
INFO is the export state."
  (let ((default (ox-talk-handout--style (plist-get info :handout-slides)
                                         "handout_slides"))
        (find (lambda (type)
                (org-element-map tree 'special-block
                  (lambda (b) (and (ox-talk-block-p b type) b))))))
    (mapc #'org-element-extract (funcall find "note"))
    (dolist (slide (funcall find "slide"))
      (let* ((parsed (ox-talk-parse-slide-line
                      (org-element-property :parameters slide)))
             (option (cdr (assoc "handout" (cdr parsed))))
             (style (if option (ox-talk-handout--style option ":handout") default))
             (title (and (car parsed)
                         (org-element-parse-secondary-string
                          (car parsed) (org-element-restriction 'headline) slide)))
             (headline (org-element-lineage slide 'headline)))
        (when (and title headline
                   (string= (ox-talk-handout--text title)
                            (ox-talk-handout--text
                             (org-element-property :title headline))))
          (setq title nil))
        (if (or (string= style "no")
                (not (or title (org-element-contents slide))))
            (org-element-extract slide)
          (org-element-put-property slide :talk-style style)
          (org-element-put-property slide :talk-title title)
          (org-element-put-property
           slide :talk-cells
           (and (member (cdr (assoc "cells" (cdr parsed))) '("yes" "t" "true"))
                (cdr (org-element-contents slide))
                t))
          (org-element-map slide 'table #'ox-talk-handout--add-header-rule)))))
  tree)

(defun ox-talk-handout--output-name (extension subtreep)
  "Return the handout's file name, ending in EXTENSION.
SUBTREEP is as in `org-export-output-file-name'."
  (let ((name (org-export-output-file-name extension subtreep)))
    (concat (file-name-sans-extension name) ox-talk-handout-suffix extension)))

;;; Citations

(defun ox-talk-handout--bib-entries (keys files)
  "Return the entries for KEYS in the BibTeX FILES.
The value is an alist of (KEY . TEXT).  Abbreviations defined with @string
have the key nil."
  (let ((case-fold-search t) entries)
    (dolist (file files)
      (when (file-readable-p file)
        (with-temp-buffer
          (insert-file-contents file)
          (with-syntax-table (let ((table (make-syntax-table)))
                               (modify-syntax-entry ?\{ "(}" table)
                               (modify-syntax-entry ?\} "){" table)
                               (dolist (c '(?\( ?\) ?\[ ?\] ?\") table)
                                 (modify-syntax-entry c "." table)))
            (while (re-search-forward
                    "^[ \t]*@\\([a-z]+\\)[ \t]*{[ \t\n]*\\([^ \t\n,}=]*\\)" nil t)
              (let ((type (downcase (match-string 1)))
                    (key (match-string 2))
                    (start (match-beginning 0)))
                (goto-char (match-end 1))
                (skip-chars-forward " \t")
                (when (ignore-errors (forward-sexp) t)
                  (let ((text (buffer-substring-no-properties start (point))))
                    (cond
                     ((string= type "string") (push (cons nil text) entries))
                     ((and (member key keys) (not (assoc key entries)))
                      (push (cons key text) entries)))))))))))
    (nreverse entries)))

(defun ox-talk-handout--manual-bibliography-p (info)
  "Non-nil if the document in INFO has its own Typst bibliography call."
  (org-element-map (plist-get info :parse-tree) '(keyword export-block)
    (lambda (e)
      (and (member (or (org-element-property :key e) (org-element-property :type e))
                   '("TYPST" "TYP"))
           (string-match-p "#bibliography(" (org-element-property :value e))))
    info t))

(defun ox-talk-handout--entries (info)
  "Return the bibliography entries cited in the document in INFO.
See `ox-talk-handout--bib-entries'."
  (if (plist-member info :talk-entries)
      (plist-get info :talk-entries)
    (let ((entries (ox-talk-handout--bib-entries
                    (org-element-map (plist-get info :parse-tree) 'citation-reference
                      (lambda (r) (org-element-property :key r)) info)
                    (or (plist-get info :bibliography)
                        (org-cite-list-bibliography-files)))))
      (plist-put info :talk-entries entries)
      entries)))

(defun ox-talk-handout--typst-citation-reference (reference contents info)
  "Convert a citation REFERENCE with CONTENTS; INFO is the export state.
A key that is in no bibliography is shown, since Typst would stop there."
  (let ((key (org-element-property :key reference)))
    (if (or (ox-talk-handout--manual-bibliography-p info)
            (assoc key (ox-talk-handout--entries info)))
        ;; The short form <key> does not allow every key, such as ":2010aa".
        (string-replace
         (format "#cite(<%s>" key)
         (format "#cite(label(%s)" (ox-talk-handout--typst-string key))
         (org-rlr-typst-citation-reference reference contents info))
      (message "Handout: citation key not found: %s" key)
      (format "*(%s?)*" (org-rlr-typst-plain-text key nil)))))

(defun ox-talk-handout--typst-bibliography (info)
  "Return a Typst bibliography call for the document in INFO, or nil."
  (let ((entries (ox-talk-handout--entries info)))
    (when (and (seq-some #'car entries)
               (not (ox-talk-handout--manual-bibliography-p info)))
      (format "#bibliography(bytes(%s), style: %s)\n"
              (ox-talk-handout--typst-string (mapconcat #'cdr entries "\n\n"))
              (ox-talk-handout--typst-string ox-talk-handout-bibliography-style)))))

(defun ox-talk-handout--print-bibliography-p (info)
  "Non-nil if the document in INFO has a \"#+print_bibliography:\" line."
  (org-element-map (plist-get info :parse-tree) 'keyword
    (lambda (k) (string= (org-element-property :key k) "PRINT_BIBLIOGRAPHY"))
    info t))

;;; Typst

(org-export-define-derived-backend 'talk-handout-typst 'rlr-typst
  :filters-alist
  '((:filter-options . ox-talk-handout--check-structure)
    (:filter-parse-tree . ox-talk-handout--prepare))
  :menu-entry
  '(?H "Export handout"
       ((?p "To PDF file"
            (lambda (a s v _b) (ox-talk-handout-export-to-pdf a s v)))
        (?o "To PDF file and open"
            (lambda (a s v _b)
              (let ((file (ox-talk-handout-export-to-pdf a s v)))
                (unless a (org-open-file file)))))
        (?t "To Typst file"
            (lambda (a s v _b) (ox-talk-handout-export-to-typst a s v)))
        (?T "To Typst buffer"
            (lambda (a s v _b) (ox-talk-handout-export-to-buffer a s v)))))
  :options-alist
  '((:subtitle "SUBTITLE" nil nil parse)
    (:institute "INSTITUTE" nil nil parse)
    (:handout-slides "HANDOUT_SLIDES" nil ox-talk-handout-slides t)
    ;; Tags such as :noslide: are for the presentation.
    (:with-tags nil "tags" nil)
    (:with-toc nil "toc" nil))
  :translate-alist
  '((citation-reference . ox-talk-handout--typst-citation-reference)
    (keyword . ox-talk-handout--typst-keyword)
    (link . ox-talk-handout--typst-link)
    (plain-text . ox-talk-handout--typst-plain-text)
    (special-block . ox-talk-handout--typst-special-block)
    (template . ox-talk-handout--typst-template)))

(defun ox-talk-handout--typst-string (string)
  "Return STRING as a Typst string."
  (concat "\"" (replace-regexp-in-string "[\\\"]" "\\\\\\&"
                                         (substring-no-properties string))
          "\""))

(defun ox-talk-handout--typst-plain-text (text info)
  "Convert TEXT, escaping what `ox-rlr-typst' leaves alone.
INFO is the export state.  Without this, a bracket could end a slide early
and a cell holding \"- 20\" would become a list."
  (let ((text (org-rlr-typst-plain-text text info)))
    (setq text (replace-regexp-in-string "[][~<]" "\\\\\\&" text))
    (setq text (replace-regexp-in-string "//" "\\\\/\\\\/" text))
    (setq text (replace-regexp-in-string
                "^\\([ \t]*\\)\\([-+=/]\\)\\([ \t]\\|$\\)" "\\1\\\\\\2\\3" text))
    (replace-regexp-in-string "^\\([ \t]*[0-9]+\\)\\.\\([ \t]\\|$\\)"
                              "\\1\\\\.\\2" text)))

(defun ox-talk-handout--typst-keyword (keyword contents info)
  "Convert KEYWORD with CONTENTS; INFO is the export state."
  (if (string= (org-element-property :key keyword) "PRINT_BIBLIOGRAPHY")
      (ox-talk-handout--typst-bibliography info)
    (org-rlr-typst-keyword keyword contents info)))

(defun ox-talk-handout--typst-cells (slide info)
  "Return the contents of SLIDE as columns; INFO is the export state."
  (let ((cells (seq-filter
                #'org-string-nw-p
                (mapcar (lambda (e) (org-export-data e info))
                        (org-element-contents slide)))))
    (if (cdr cells)
        (format "#handout-cells(\n%s)"
                (mapconcat (lambda (c) (format "[\n%s\n],\n" (string-trim c)))
                           cells ""))
      (or (car cells) ""))))

(defun ox-talk-handout--typst-special-block (block contents info)
  "Convert BLOCK with CONTENTS; INFO is the export state.
Slides become boxes, \"cell\" blocks only hold a column together, and
any other block calls the Typst function of the same name."
  (let ((style (org-element-property :talk-style block))
        (title (org-string-nw-p
                (org-export-data (org-element-property :talk-title block) info)))
        (body (string-trim
               (if (org-element-property :talk-cells block)
                   (ox-talk-handout--typst-cells block info)
                 (or contents "")))))
    (cond
     ;; Everything on the slide was meant for iA Presenter alone.
     ((and style (string-empty-p body) (org-element-contents block)) "")
     ((equal style "boxed")
      (format "#handout-slide(%s)[\n%s\n]\n\n"
              (if title (format "title: [%s]" title) "") body))
     ((equal style "plain")
      (concat "#parbreak()\n" (and title (format "#strong[%s]\n\n" title)) body
              "\n#parbreak()\n"))
     ((ox-talk-block-p block "cell") (concat body "\n\n"))
     (t (org-rlr-typst-special-block block contents info)))))

(defun ox-talk-handout--typst-link (link desc info)
  "Convert LINK with description DESC; INFO is the export state.
Images are limited in size.  Give one a size of its own with a line such
as \"#+attr_typst: :width 50%\"."
  (if (not (and (org-export-inline-image-p link org-html-inline-image-rules)
                (not desc)))
      (org-rlr-typst-link link desc info)
    (let ((path (org-element-property :path link)))
      (cond
       ((not (string= (org-element-property :type link) "file"))
        (let ((url (org-element-property :raw-link link)))
          (format "#link(%s)[%s]" (ox-talk-handout--typst-string url)
                  (ox-talk-handout--typst-plain-text url info))))
       ((not (file-exists-p path))
        (message "Handout: missing image left out: %s" path)
        "")
       (t
        (let* ((parent (org-element-lineage link 'paragraph))
               (caption (org-export-data (org-export-get-caption parent) info))
               (name (org-element-property :name parent))
               (options (mapconcat
                         (lambda (o) (format ", %s: %s" (car o) (cdr o)))
                         (org-rlr-typst--attrs parent) "")))
          (org-rlr-typst--figure-wrap
           (format "#handout-image(%s%s)"
                   (ox-talk-handout--typst-string
                    (if (file-name-absolute-p path) (expand-file-name path) path))
                   options)
           caption
           (and (org-string-nw-p name) (org-rlr-typst--label name)))))))))

(defun ox-talk-handout--lines (data)
  "Split DATA, Org objects from a keyword, into lines at each double backslash.
Return a list of lists of objects.  Org itself misreads a double backslash
that comes right before a word."
  (mapcar (lambda (line)
            (org-element-parse-secondary-string
             line (org-element-restriction 'keyword)))
          (split-string (ox-talk-handout--text data)
                        "\\\\\\\\" t "[ \t\n]+")))

(defun ox-talk-handout--front-matter (info)
  "Return an alist of (NAME . LINES) for the title block of INFO.
LINES is as in `ox-talk-handout--lines'."
  (cl-loop for (name . data) in
           `(("title" . ,(and (plist-get info :with-title) (plist-get info :title)))
             ("subtitle" . ,(plist-get info :subtitle))
             ("author" . ,(and (plist-get info :with-author) (plist-get info :author)))
             ("institute" . ,(plist-get info :institute))
             ("date" . ,(and (plist-get info :with-date) (org-export-get-date info))))
           for lines = (and data (ox-talk-handout--lines data))
           when lines collect (cons name lines)))

(defun ox-talk-handout--typst-template (contents info)
  "Return the whole Typst document around CONTENTS; INFO is the export state."
  (let* ((front (ox-talk-handout--front-matter info))
         (author (cdr (assoc "author" front)))
         (join (lambda (lines separator)
                 (mapconcat (lambda (line) (string-trim (org-export-data line info)))
                            lines separator))))
    (concat
     (and (org-rlr-typst--uses-math-p info)
          (concat (plist-get info :rlr-typst-mitex-import) "\n\n"))
     ox-talk-handout-typst-template "\n"
     (and (assoc "title" front)
          (format "#set document(title: [%s])\n"
                  (funcall join (cdr (assoc "title" front)) " ")))
     (and author
          (format "#set document(author: %s)\n"
                  (ox-talk-handout--typst-string
                   (mapconcat #'ox-talk-handout--text author ", "))))
     (and front
          (format "#handout-title(\n%s)\n\n"
                  (mapconcat (lambda (item)
                               (format "  %s: [%s],\n" (car item)
                                       (funcall join (cdr item) " \\ ")))
                             front "")))
     contents
     ;; Typst needs a bibliography to format citations, even if none is printed.
     (unless (ox-talk-handout--print-bibliography-p info)
       (when-let* ((bibliography (ox-talk-handout--typst-bibliography info)))
         (concat "\n#show bibliography: none\n" bibliography))))))

(defun ox-talk-handout--compile (file)
  "Compile the Typst FILE to PDF and return the PDF's name.
Images may be anywhere, so the whole disk is Typst's project folder."
  (let ((org-rlr-typst-compile-command
         (if (member "--root" org-rlr-typst-compile-command)
             org-rlr-typst-compile-command
           (append org-rlr-typst-compile-command '("--root" "/")))))
    (org-rlr-typst-compile file)))

;;; Commands

;;;###autoload
(defun ox-talk-handout-export-to-buffer (&optional async subtreep visible-only)
  "Export the current lecture's handout to a Typst buffer.
ASYNC, SUBTREEP, and VISIBLE-ONLY are as in `org-export-to-buffer'."
  (interactive)
  (org-export-to-buffer 'talk-handout-typst "*Org Handout Export*"
    async subtreep visible-only))

;;;###autoload
(defun ox-talk-handout-export-to-typst (&optional async subtreep visible-only)
  "Export the current lecture's handout to a Typst file.
ASYNC, SUBTREEP, and VISIBLE-ONLY are as in `org-export-to-file'.  Return
the file's name."
  (interactive)
  (let ((org-export-coding-system 'utf-8-unix))
    (org-export-to-file 'talk-handout-typst
        (ox-talk-handout--output-name ".typ" subtreep)
      async subtreep visible-only)))

;;;###autoload
(defun ox-talk-handout-export-to-pdf (&optional async subtreep visible-only)
  "Export the current lecture's handout to a PDF file.
ASYNC, SUBTREEP, and VISIBLE-ONLY are as in `org-export-to-file'.  Return
the file's name."
  (interactive)
  (let ((org-export-coding-system 'utf-8-unix))
    (org-export-to-file 'talk-handout-typst
        (ox-talk-handout--output-name ".typ" subtreep)
      async subtreep visible-only nil nil #'ox-talk-handout--compile)))

(provide 'ox-talk-handout)
;;; ox-talk-handout.el ends here
