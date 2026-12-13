;;; init.el --- Emacs config -*- lexical-binding: t; -*-

;;;; Startup and language-server performance
;; Collect garbage rarely while starting up, then go back to the default.
(setq gc-cons-threshold (* 100 1024 1024))
(add-hook 'emacs-startup-hook (lambda () (setq gc-cons-threshold 800000)))
;; Read language-server output in 1 MB chunks (eglot sends large JSON replies).
(setq read-process-output-max (* 1024 1024))

;;;; Known warnings from Fedora packages
;; These packaged startup files lack the `lexical-binding' cookie Emacs looks for.
;; Silence only these two, so the warning still shows for other files.
(require 'warnings)
(dolist (file '("cmake-init.el" "erlang-init.el"))
  (add-to-list 'warning-suppress-log-types
               (list 'files 'missing-lexbind-cookie
                     (concat "/usr/share/emacs/site-lisp/site-start.d/" file))))

;;;; Package archives
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)

(require 'use-package)
(setq use-package-always-ensure t)

;;;; Look & basics
(setq custom-file (locate-user-emacs-file "custom.el"))
(load custom-file 'noerror)

(setq inhibit-startup-screen t
      ring-bell-function #'ignore
      use-short-answers t
      create-lockfiles nil
      backup-directory-alist `(("." . ,(locate-user-emacs-file "backups")))
      auto-save-file-name-transforms `((".*" ,(locate-user-emacs-file "auto-save/") t))
      require-final-newline t)
;; Backups and auto-saves can hold copies of private files: keep both folders owner-only.
(dolist (dir '("backups/" "auto-save/"))
  (let ((path (locate-user-emacs-file dir)))
    (make-directory path t)
    (set-file-modes path #o700)))
;; Never make backup copies of secrets files (.env, .env.local, ...).
(setq backup-enable-predicate
      (lambda (name)
        (and (normal-backup-enable-predicate name)
             (not (string-match-p "\\(?:\\`\\|/\\)\\.env\\(?:\\..*\\)?\\'" name)))))
(setq-default indent-tabs-mode nil)
(put 'downcase-region 'disabled nil)    ; C-x C-l without the confirmation prompt

(load-theme 'modus-vivendi t)
(when (find-font (font-spec :family "Source Code Pro"))
  (set-face-attribute 'default nil :family "Source Code Pro" :height 110))

(when (display-graphic-p)
  (tool-bar-mode -1)
  (scroll-bar-mode -1))
(menu-bar-mode -1)
(column-number-mode 1)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)

(recentf-mode 1)
(savehist-mode 1)
(save-place-mode 1)
(global-auto-revert-mode 1)
(electric-pair-mode 1)
(which-key-mode 1)

;;;; Completion: minibuffer
(use-package vertico
  :init (vertico-mode))

(use-package orderless
  :custom
  (completion-styles '(orderless basic))
  (completion-category-overrides '((file (styles partial-completion)))))

(use-package marginalia
  :init (marginalia-mode))

(use-package consult
  :bind (("C-x b"   . consult-buffer)
         ("M-y"     . consult-yank-pop)
         ("M-g g"   . consult-goto-line)
         ("M-g i"   . consult-imenu)
         ("M-s l"   . consult-line)
         ("M-s r"   . consult-ripgrep)
         ("M-s f"   . consult-fd)))

;;;; Completion: in-buffer
(use-package corfu
  :custom
  (corfu-auto t)
  (corfu-auto-delay 0.2)
  (corfu-cycle t)
  :init (global-corfu-mode))

;;;; Git
(use-package magit
  :bind ("C-x g" . magit-status))

(use-package diff-hl
  :hook ((magit-pre-refresh  . diff-hl-magit-pre-refresh)
         (magit-post-refresh . diff-hl-magit-post-refresh))
  :init (global-diff-hl-mode))

;;;; Languages: tree-sitter + eglot (LSP)
(use-package treesit-auto
  :custom (treesit-auto-install 'prompt)   ; asks once per language to build the grammar
  :config
  (treesit-auto-add-to-auto-mode-alist 'all)
  (global-treesit-auto-mode))

(use-package erlang)

;; Ansible (Fedora infrastructure): turn on ansible-mode for YAML files in a
;; project with an ansible.cfg, except inventory files. treesit-auto opens
;; YAML in yaml-ts-mode, so hook both modes.
(use-package ansible
  :preface
  (defun my/maybe-enable-ansible ()
    (let ((name (or buffer-file-name default-directory)))
      (when (and (locate-dominating-file name "ansible.cfg")
                 (not (string-match-p "inventory\\.ya?ml\\'" name)))
        (ansible-mode 1))))
  :hook ((yaml-mode yaml-ts-mode) . my/maybe-enable-ansible))

(use-package eglot
  :ensure nil
  :hook ((go-ts-mode rust-ts-mode python-ts-mode
          js-ts-mode typescript-ts-mode tsx-ts-mode
          erlang-mode) . eglot-ensure)
  :config
  (add-to-list 'eglot-server-programs
               '((python-mode python-ts-mode) . ("basedpyright-langserver" "--stdio")))
  (add-to-list 'eglot-server-programs
               '(erlang-mode . ("elp" "server"))))

;; Format on save where the language server formats well.
(defun my/eglot-format-on-save ()
  (add-hook 'before-save-hook #'eglot-format-buffer nil t))
(add-hook 'go-ts-mode-hook   #'my/eglot-format-on-save)
(add-hook 'rust-ts-mode-hook #'my/eglot-format-on-save)

;;;; Terminal backend for claude-code-ide
;; The first session asks how to get ghostel's native module: download it.
;; Building it needs zig 0.17; Fedora 45 has 0.16.
(use-package ghostel
  :custom
  ;; Outside the package directory, so package updates don't delete it.
  (ghostel-module-directory (locate-user-emacs-file "ghostel/")))

;; Fallback: set `claude-code-ide-terminal-backend' to `vterm'.
;; Needs libvterm-devel + cmake.
(use-package vterm
  :custom
  (vterm-always-compile-module t)
  (vterm-max-scrollback 10000))

;;;; Claude Code IDE integration
(use-package claude-code-ide
  :vc (:url "https://github.com/manzaltu/claude-code-ide.el" :rev :newest)
  :bind ("C-c C-'" . claude-code-ide-menu)
  :demand t                             ; load at startup so the auto-start hook works
  :custom (claude-code-ide-terminal-backend 'ghostel)
  :config
  (claude-code-ide-emacs-tools-setup))

;;;; Auto-start a Claude session the first time a project file is opened.
;; Sessions inherit permissions.defaultMode ("auto") from ~/.claude/settings.json.
;; Toggle off with M-x my/claude-auto-start-mode.
(defvar my/claude-auto-start--pending (make-hash-table :test 'equal)
  "Project roots with a session start already scheduled.")

(defun my/claude-auto-start--project-has-session-p (root)
  (seq-some (lambda (s)
              (buffer-live-p (claude-code-ide-mcp-session-buffer s)))
            (claude-code-ide-mcp--sessions-for-project root)))

(defun my/claude-auto-start--maybe ()
  "Start Claude Code for this buffer's project unless one is already running."
  (when-let* (((not noninteractive))
              (file buffer-file-name)
              ((not (file-remote-p file)))
              ((not (string-match-p "/\\.git/" file)))          ; commit messages etc.
              ((not (file-in-directory-p file package-user-dir))) ; installed packages
              (project (project-current))
              (root (expand-file-name (project-root project)))
              ((not (gethash root my/claude-auto-start--pending)))
              ((not (my/claude-auto-start--project-has-session-p root))))
    (puthash root t my/claude-auto-start--pending)
    (let ((buf (current-buffer)))
      ;; Defer until the file has finished opening, and keep focus on it.
      (run-with-idle-timer
       0.5 nil
       (lambda ()
         (unwind-protect
             (when (and (buffer-live-p buf)
                        (not (my/claude-auto-start--project-has-session-p root)))
               (with-current-buffer buf
                 (let ((claude-code-ide-focus-on-open nil))
                   (claude-code-ide))))
           (remhash root my/claude-auto-start--pending)))))))

(define-minor-mode my/claude-auto-start-mode
  "Start a Claude Code session when a file in a new project is opened."
  :global t
  (if my/claude-auto-start-mode
      (add-hook 'find-file-hook #'my/claude-auto-start--maybe)
    (remove-hook 'find-file-hook #'my/claude-auto-start--maybe)))

(my/claude-auto-start-mode 1)

;;; init.el ends here
