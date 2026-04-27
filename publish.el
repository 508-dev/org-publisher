;;; publish.el --- Batch org-roam to HTML export -*- lexical-binding: t -*-

;;; Configuration — edit these to match your setup
(defvar op/org-dir      (expand-file-name "~/Org"))
(defvar op/output-dir   (expand-file-name "~/src/org-publisher/output"))
;; If your emacs packages live elsewhere (Doom: ~/.emacs.d/.local/elpa, etc.)
(defvar op/elpa-dir     (expand-file-name "~/.emacs.spacemacs/elpa/30.2/develop"))

;;; Bootstrap packages
(require 'package)
(setq package-user-dir op/elpa-dir)
(package-initialize)

(require 'org)
(require 'ox-html)
(require 'org-roam)

;;; Org-roam setup
(setq org-roam-directory op/org-dir
      org-roam-db-update-on-save nil)   ; no file watchers in batch mode

;; Build/refresh the roam DB so node lookups work
(org-roam-db-sync 'force)

;;; ID link fix
;; org-publish can't resolve id: links in batch mode because org-id-locations
;; is empty. This advice intercepts org-html-link for id: types and resolves
;; them via the org-roam DB instead, computing the correct relative HTML path.
(defun op/org-html-link--resolve-id (orig-fn link desc info)
  (if (not (string= (org-element-property :type link) "id"))
      (funcall orig-fn link desc info)
    (let* ((id   (org-element-property :path link))
           (node (org-roam-node-from-id id)))
      (if (not node)
          (funcall orig-fn link desc info)   ; unknown id, let default handle it
        (let* ((src-file    (plist-get info :input-file))
               (target-file (org-roam-node-file node))
               (rel-path    (file-relative-name
                             (file-name-sans-extension target-file)
                             (file-name-directory src-file)))
               (href        (concat rel-path ".html"))
               (label       (if (and desc (not (string-empty-p (string-trim desc))))
                                desc
                              (org-roam-node-title node))))
          (format "<a href=\"%s\">%s</a>" href label))))))

(advice-add 'org-html-link :around #'op/org-html-link--resolve-id)

;;; Publish configuration
(setq org-publish-project-alist
      `(("op-html"
         :base-directory        ,op/org-dir
         :base-extension        "org"
         :exclude               "sync-conflict\\|\\.stversions"
         :publishing-directory  ,op/output-dir
         :recursive             t
         :publishing-function   org-html-publish-to-html
         :with-toc              t
         :with-author           nil
         :with-creator          nil
         :section-numbers       nil
         :html-validation-link  nil
         :with-broken-links     mark              ; render broken links as-is, don't abort
         :auto-sitemap          t
         :sitemap-filename      "index.html"
         :sitemap-title         "Notes")

        ("op-static"
         :base-directory        ,op/org-dir
         :base-extension        "css\\|js\\|png\\|jpg\\|gif\\|pdf\\|svg\\|webp"
         :publishing-directory  ,op/output-dir
         :recursive             t
         :publishing-function   org-publish-attachment)

        ("op-all" :components ("op-html" "op-static"))))
