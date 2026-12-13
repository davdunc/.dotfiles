# Put the files in this repo where they are used. See README.org.

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

REPO    := $(CURDIR)
BACKUPS := $(HOME)/.local/share/dotfile-backups

# <path in this repo>:<symlink under $HOME>
LINKS := \
  emacs/init.el:.config/emacs/init.el \
  shell/environment.d/50-dev.conf:.config/environment.d/50-dev.conf \
  shell/bashrc.d/dev.sh:.bashrc.d/dev.sh

# Copied, not linked: the sandbox write-protects ~/.claude/settings.json, and a
# symlink into this repo would get around that.
CLAUDE_SRC := $(REPO)/claude/settings.json
CLAUDE_DST := $(HOME)/.claude/settings.json

# A template, copied only when there is no config yet. The real one has account
# details, so it stays out of this public repo.
AWS_SRC := $(REPO)/aws/config.example
AWS_DST := $(HOME)/.aws/config

.PHONY: help install link claude aws diff check

help: ## List the targets
	@sed -nE 's/^([a-z]+):[^#]*## (.*)/  \1\t\2/p' Makefile | expand -t 12

install: link claude aws ## Link the dotfiles, copy the Claude settings and AWS template

link: ## Create the symlinks, moving anything in the way to the backup directory
	@for l in $(LINKS); do \
	  src="$(REPO)/$${l%%:*}"; dst="$(HOME)/$${l#*:}"; \
	  if [ -L "$$dst" ] && [ "$$(readlink "$$dst")" = "$$src" ]; then \
	    echo "ok      $$dst"; continue; \
	  fi; \
	  mkdir -p "$$(dirname "$$dst")"; \
	  if [ -e "$$dst" ] || [ -L "$$dst" ]; then \
	    mkdir -p "$(BACKUPS)"; \
	    bak="$(BACKUPS)/$$(basename "$$dst").$$(date +%Y%m%d%H%M%S)"; \
	    mv "$$dst" "$$bak"; echo "backup  $$dst -> $$bak"; \
	  fi; \
	  ln -s "$$src" "$$dst"; echo "linked  $$dst"; \
	done

claude: ## Copy the Claude settings, showing the diff and backing up the live file
	@jq empty "$(CLAUDE_SRC)"
	@if cmp -s "$(CLAUDE_DST)" "$(CLAUDE_SRC)"; then \
	  echo "ok      $(CLAUDE_DST)"; exit 0; \
	fi; \
	mkdir -p "$$(dirname "$(CLAUDE_DST)")"; \
	if [ -e "$(CLAUDE_DST)" ]; then \
	  diff -u "$(CLAUDE_DST)" "$(CLAUDE_SRC)" || [ $$? -eq 1 ]; \
	  mkdir -p "$(BACKUPS)"; \
	  bak="$(BACKUPS)/claude-settings.json.$$(date +%Y%m%d%H%M%S)"; \
	  cp -p "$(CLAUDE_DST)" "$$bak"; echo "backup  $(CLAUDE_DST) -> $$bak"; \
	fi; \
	cp "$(CLAUDE_SRC)" "$(CLAUDE_DST)"; echo "copied  $(CLAUDE_DST)"

aws: ## Copy the AWS config template, only if there is no AWS config yet
	@if [ -e "$(AWS_DST)" ] || [ -L "$(AWS_DST)" ]; then \
	  echo "ok      $(AWS_DST)"; exit 0; \
	fi; \
	[ -d "$(HOME)/.aws" ] || mkdir -m 700 "$(HOME)/.aws"; \
	install -m 600 "$(AWS_SRC)" "$(AWS_DST)"; \
	echo "copied  $(AWS_DST) (template: fill in your values there)"

diff: ## Show what "make claude" would change in the live Claude settings
	@diff -uN "$(CLAUDE_DST)" "$(CLAUDE_SRC)" || [ $$? -eq 1 ]

check: ## Validate the JSON and confirm everything is in place (changes nothing)
	@jq empty "$(CLAUDE_SRC)"; rc=0; \
	for l in $(LINKS); do \
	  src="$(REPO)/$${l%%:*}"; dst="$(HOME)/$${l#*:}"; \
	  if [ -e "$$src" ] && [ "$$(readlink "$$dst" || true)" = "$$src" ]; then \
	    echo "ok      $$dst"; \
	  else echo "WRONG   $$dst is not a link to $$src"; rc=1; fi; \
	done; \
	if cmp -s "$(CLAUDE_DST)" "$(CLAUDE_SRC)"; then echo "ok      $(CLAUDE_DST)"; \
	else echo "DIFFERS $(CLAUDE_DST) (see: make diff)"; rc=1; fi; \
	if [ -e "$(AWS_DST)" ]; then echo "ok      $(AWS_DST)"; \
	else echo "MISSING $(AWS_DST) (see: make aws)"; rc=1; fi; \
	exit $$rc
