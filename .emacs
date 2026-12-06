;; -*- lexical-binding: t; -*-
;; Portable Emacs configuration (WSL, Linux, macOS, Windows).

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(custom-enabled-themes '(solarized-duskfox))
 '(custom-safe-themes
   '("f7f98d620ddcbd718f95b7400f7dd0e505150718913cfa95fffb37cbffaab063"
     "f863baf112b043a1d9924abe387c96639af2fa74c4f681766cf0909f0ae51fa4"
     "cbe7f2b12e2739b720225769cdc3a69dfb8a31544d5f86960a3fbdae4c58c0b8"
     "2b0fcc7cc9be4c09ec5c75405260a85e41691abb1ee28d29fcd5521e4fca575b"
     default))
 '(inhibit-startup-screen t)
 '(package-selected-packages
   '(0blayout alabaster-themes casual-bookmarks casual-calc casual-dired
	      casual-ibuffer casual-info casual-isearch
	      casual-re-builder casual-suite consult display-theme eat
	      faff-theme horoscope json-mode magit magit-gh
	      magit-gh-pulls magit-gha-badge marginalia markdown-mode
	      markdown-preview-mode solarized-theme treesit-auto
	      use-package vertico yaml-mode))
 '(xterm-mouse-mode t)
 '(xterm-mouse-utf-8 t))

(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(default ((t (:family "Consolas" :foundry "MS  " :slant normal :weight regular :height 120 :width normal)))))

;;; Early init / startup
(setq inhibit-startup-screen t)

;;; Package bootstrap — must come first
(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(setq package-install-upgrade-built-in t)
(package-initialize)

;; Load cached archive contents first so startup does not hit the network every time;
;; only refresh from ELPA/MELPA when no local cache exists yet (first run).
(when (fboundp 'package-read-all-archive-contents)
  (ignore-errors (package-read-all-archive-contents)))
(unless package-archive-contents
  (package-refresh-contents))

(unless (package-installed-p 'use-package)
  (package-install 'use-package))
(require 'use-package)
(setq use-package-always-ensure t)

;;; Packages
(use-package vertico :init (vertico-mode))
(use-package marginalia
  :init (marginalia-mode)
  :config
  (setq marginalia-file-time-type 'absolute))

(use-package transient
  :ensure t
  :defer t)

(use-package consult)
(use-package magit)
(use-package eat
  :custom
  (eat-kill-buffer-on-exit t))
(use-package ansi-color
  :ensure nil
  :hook (shell-mode . ansi-color-for-comint-mode-on))
(use-package casual-suite)

(use-package treesit-auto
  :config (global-treesit-auto-mode))

;; Built into Emacs 29+; only install from MELPA on older Emacs versions.
(when (< emacs-major-version 29)
  (use-package csharp-mode))
(use-package csv-mode)
(use-package json-mode)
(use-package yaml-mode)
(use-package markdown-mode)

;; Theme packages (install so they're available to switch to)
(use-package solarized-theme)
(use-package alabaster-themes)

;;; Casual keybindings — deferred until the relevant modes load
(with-eval-after-load 'calc
  (keymap-set calc-mode-map "C-o" #'casual-calc-tmenu))
(with-eval-after-load 'dired
  (keymap-set dired-mode-map "C-o" #'casual-dired-tmenu))
(with-eval-after-load 'isearch
  (keymap-set isearch-mode-map "<f2>" #'casual-isearch-tmenu))
(with-eval-after-load 'ibuffer
  (keymap-set ibuffer-mode-map "C-o" #'casual-ibuffer-tmenu)
  (keymap-set ibuffer-mode-map "F"   #'casual-ibuffer-filter-tmenu)
  (keymap-set ibuffer-mode-map "s"   #'casual-ibuffer-sortby-tmenu))
(with-eval-after-load 'info
  (keymap-set Info-mode-map "C-o" #'casual-info-tmenu))
(with-eval-after-load 're-builder
  (keymap-set reb-mode-map      "C-o" #'casual-re-builder-tmenu)
  (keymap-set reb-lisp-mode-map "C-o" #'casual-re-builder-tmenu))
(with-eval-after-load 'bookmark
  (keymap-set bookmark-bmenu-mode-map "C-o" #'casual-bookmarks-tmenu))

(keymap-global-set "M-g" #'casual-avy-tmenu)

;;; Auto-revert log files
(add-to-list 'auto-mode-alist '("\\.log\\'" . auto-revert-mode))

;;; Cross-platform GUI font fallback
(when (display-graphic-p)
  (condition-case nil
      (set-frame-font "Consolas-12" nil t)
    (error
     (condition-case nil
         (set-frame-font "Menlo-12" nil t)
       (error (set-frame-font "DejaVu Sans Mono-12" nil t))))))

;;; TRAMP (AWS SSM + Windows-only overrides)
(use-package tramp
  :config
  ;; Define SSM as a TRAMP method: C-x C-f /ssm:i-0abc1234def56789a:/path/to/file
  (add-to-list 'tramp-methods
               '("ssm"
                 (tramp-login-program "aws")
                 (tramp-login-args (("ssm" "start-session" "--target" "%h")))
                 (tramp-remote-shell "/bin/bash")
                 (tramp-remote-shell-args ("-i" "-c")))))

(when (eq system-type 'windows-nt)
  (with-eval-after-load 'tramp
    (setq tramp-connection-type 'pipe)
    (setq tramp-encoding-shell "cmd.exe")
    (tramp-cleanup-all-connections)))
