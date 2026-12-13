# .dotfiles: Development Specification

**Status:** Living document
**Applies to:** everything in this repo

What must be true of this repo, in enough detail to rebuild it. If a change makes a
statement here false, update the statement in the same commit.

## Scope

This repo holds editor, shell and Claude Code configuration for Fedora workstations, an AWS
config template, and the `Makefile` that puts them in place.

| Concern | Where it lives |
|---|---|
| What each file must do, and where it goes | This document |
| How to install, for a person | [`../README.org`](../README.org) |
| Packages, toolchains, language servers, git identity | The private `newlaptop` repo, whose `setup-workstation.sh` clones this one |

### Non-goals

- Installing software. These files assume the tools exist, and cope when optional ones don't.
- Supporting several users or system-wide installation. That is why this is not an RPM.
- Supporting systems other than Fedora with GNOME and bash.

## Fixed rules

1. **The Claude settings are copied, never symlinked.** Claude Code's sandbox write-protects
   `~/.claude/settings.json`. A symlink into this repo, which sandboxed commands can write,
   would get around that.
2. **SSH private keys and the GitHub CLI token stay unreadable to Claude.** The deny rules
   for `~/.ssh/id_*` and `~/.config/gh/hosts.yml` stay, even though `~/.ssh` is in
   `allowRead`.
3. **This repo is public.** No secrets, tokens, private host names or account details.
4. **Nothing is overwritten without a backup**, and backups never go beside the original:
   Fedora's `~/.bashrc` sources every file in `~/.bashrc.d/`.
5. **Installing is safe to repeat.** A second run changes nothing.

## Files and placement

| Source | Target | How |
|---|---|---|
| `emacs/init.el` | `~/.config/emacs/init.el` | symlink |
| `shell/environment.d/50-dev.conf` | `~/.config/environment.d/50-dev.conf` | symlink |
| `shell/bashrc.d/dev.sh` | `~/.bashrc.d/dev.sh` | symlink |
| `claude/settings.json` | `~/.claude/settings.json` | copy |
| `aws/config.example` | `~/.aws/config` | copy, only if there is none |

The AWS file is a template with placeholder values. The real start URL, account IDs and
roles go only in `~/.aws/config` (rule 3). It is not symlinked, because an AWS config can run
commands (`credential_process`) and sandboxed commands can write to this repo.

Symlinks are absolute. The `Makefile` is the only code that defines these locations.

## Makefile

Needs `bash`, `make`, `jq` and `diff`. Backups go to `~/.local/share/dotfile-backups/`,
named `<file>.<YYYYmmddHHMMSS>`.

| Target | Must do |
|---|---|
| `help` (default) | List the targets. |
| `install` | Run `link`, then `claude`, then `aws`. |
| `link` | For each symlink: leave it if it is already correct; otherwise move whatever is at the target to the backups, then link. Create missing parent directories. |
| `claude` | Stop if the repo's JSON is invalid. Do nothing if the live file is identical. Otherwise print the diff, back up the live file, and copy. Does not ask for confirmation. |
| `aws` | Do nothing if `~/.aws/config` exists, whatever it contains. Otherwise copy the template with mode `600`, creating `~/.aws` with mode `700` if missing. |
| `diff` | Show what `claude` would change. Changes nothing; succeeds whether or not there are differences. |
| `check` | Validate the JSON, confirm every link and the Claude copy, and confirm `~/.aws/config` exists. Changes nothing; fails if anything is wrong. |

`claude` and `aws` write files the sandbox protects, so a person runs them, not Claude. The
sandbox also hides `~/.aws`, so `check` reports that file as missing when Claude runs it.

## Shell

Variables are split by who needs them.

**`50-dev.conf`** is read by systemd's user manager at login, so the whole desktop session
gets it, including Emacs started from the menu. It is `KEY=VALUE` with `${VAR}` expansion,
not a shell script.

| Variable | Value |
|---|---|
| `PATH` | `~/.local/bin`, `~/.cargo/bin`, `~/go/bin`, then the existing `PATH` |
| `GOPATH` | `~/go` |
| `EDITOR`, `VISUAL` | `emacs -nw` |
| `COLORTERM` | `truecolor` |

**`dev.sh`** is sourced by each interactive bash. It must:

- add the same three `PATH` directories only if missing, for logins that skip
  `environment.d`, such as SSH
- set `GOPATH`, `EDITOR` and `VISUAL` if unset, and always set `COLORTERM`
- hook in `fnm` (with `--use-on-cd`) and `direnv`, each only if installed
- define `newlaptop-version`, which compares the `newlaptop` checkout with what was last
  applied, as recorded in `~/.local/share/newlaptop/applied` (`repo=`, `version=`,
  `build=`, `host=`, `date=`). It must work when that file, or its `repo=` line, is missing.

## Emacs

One file, for Emacs 31. Packages come from GNU ELPA, NonGNU ELPA and MELPA through
`use-package`, which installs missing ones at startup.

**Defaults**

- `modus-vivendi` theme; Source Code Pro 11pt if installed; no tool, scroll or menu bar;
  line numbers in code buffers.
- Spaces, not tabs. Final newline on save. No bell, no lock files.
- Customize writes to `custom.el`, not `init.el`.
- The missing `lexical-binding` warning is silenced only for Fedora's `cmake-init.el` and
  `erlang-init.el`, by full path. It must still show for any other file.
- Backups and auto-saves go to `backups/` and `auto-save/` in the Emacs directory, both
  mode `700`. `.env` and `.env.*` files are never backed up.
- On: `recentf`, `savehist`, `save-place`, `global-auto-revert`, `electric-pair`,
  `which-key`.

**Completion:** `vertico`, `orderless`, `marginalia` and `consult` in the minibuffer; `corfu`
in buffers, automatic after 0.2 s.

| Key | Command | Needs |
|---|---|---|
| `C-x b` | `consult-buffer` | |
| `M-y` | `consult-yank-pop` | |
| `M-g g` / `M-g i` | `consult-goto-line` / `consult-imenu` | |
| `M-s l` | `consult-line` | |
| `M-s r` | `consult-ripgrep` | `rg` |
| `M-s f` | `consult-fd` | `fd` |
| `C-x g` | `magit-status` | `git` |
| `C-c C-'` | `claude-code-ide-menu` | `claude` |

**Git:** `magit`, and `diff-hl` refreshed around magit operations.

**Languages:** tree-sitter modes through `treesit-auto`, which asks before building a
grammar. `eglot` starts automatically:

| Language | Server | Format on save |
|---|---|---|
| Go | `gopls` | yes |
| Rust | `rust-analyzer` | yes |
| Python | `basedpyright-langserver --stdio` | no |
| JavaScript, TypeScript, TSX | `typescript-language-server` | no |
| Erlang (`erlang-mode`) | `elp server` | no |

`ansible-mode` turns on for YAML files under a directory with an `ansible.cfg`, except
inventory files.

**Claude Code:** `claude-code-ide` from GitHub (not MELPA) on `ghostel`, with its Emacs tools
enabled. `ghostel` needs a native module, kept in `ghostel/` in the Emacs directory so
package updates don't delete it. It must ask before downloading or building the module.
`vterm` stays installed as the fallback backend.

`my/claude-auto-start-mode`, on by default, starts a session the first time a
project file is opened. It must not start one:

- in batch mode, or for a remote file
- for files inside `.git/` or the installed-packages directory
- outside a project
- when the project already has a session, or one is starting

Focus stays on the opened file.

## Claude Code settings

User-level settings, so they apply to every project.

| Setting | Value | Why |
|---|---|---|
| `permissions.defaultMode` | `auto` | Emacs sessions inherit it |
| `permissions.allow` | See below | Skip prompts for routine commands |
| `permissions.deny` | `Read` of `~/.ssh/id_*` and `~/.config/gh/hosts.yml` | Rule 2; also hides them from sandboxed commands |
| `sandbox.enabled` | `true` | |
| `sandbox.autoAllowBashIfSandboxed` | `true` | The sandbox is the safety net |
| `sandbox.failIfUnavailable` | `true` | Never run unsandboxed silently |
| `sandbox.excludedCommands` | `podman *`, `git push *`, `qemu-system-x86_64 *` | Rootless Podman can't nest in bubblewrap; pushes need SSH and the hidden key; QEMU needs `/dev/kvm`, which no sandbox setting can expose |
| `sandbox.filesystem.allowRead` | `~/.ssh` | `known_hosts` and SSH config |
| `hooks.Notification` | `notify-send` | The terminals used show no notification of their own |
| `enabledPlugins` | `aws-core` and `aws-agents`, from `claude-plugins-official` | AWS skills and tools |
| `extraKnownMarketplaces` | `davdunc/davdunc-plugins` on GitHub | Public marketplace for personal plugins |
| `theme` | `dark` | |
| `autoMode.environment` | Generic description of the machine | Context for auto mode; keep it free of private details (rule 3) |

Allowed without asking:

- **Git, read-only:** `status`, `diff`, `log`, `show`, `branch`, `blame`, `remote -v`
- **GitHub CLI, read-only:** `gh pr view`, `gh pr list`, `gh issue view`, `gh issue list`
- **Files:** `rg`, `fd`, `jq`, `ls`, `cat`, `head`, `tail`, `wc`
- **Go:** `build`, `test`, `vet`
- **Rust:** `cargo build`, `test`, `check`, `clippy`
- **Python:** `uv run pytest`, `uv sync`
- **Node:** `npm test`, `npm run build`, `npm run lint`
- **Erlang:** `rebar3 compile`, `eunit`, `ct`; `erlc`

## How to verify

```bash
make check                                  # JSON, links and the live copy
bash -n shell/bashrc.d/dev.sh && shellcheck shell/bashrc.d/dev.sh
emacs --batch --eval '(with-temp-buffer (insert-file-contents "emacs/init.el")
  (emacs-lisp-mode) (check-parens))'        # balanced parentheses only
```

To test the `Makefile` without touching your own files, give it an empty home. Run it
twice; the second run must report only `ok`:

```bash
t=$(mktemp -d); HOME=$t make install; HOME=$t make install; HOME=$t make check
```

## Known gaps

| # | Gap | Fix |
|---|---|---|
| G1 | No CI. Nothing runs the checks above automatically. | A GitHub Actions workflow running them |
| G2 | `claude-code-ide` follows its newest commit, and other packages are unpinned, so a new machine can get different versions. | Pin revisions if a break happens |
| G3 | `make claude` replaces live settings without asking, including changes Claude Code made itself. The backup is the only safeguard. | Run `make diff` first; add a prompt if this bites |
| G4 | Auto-start relies on private `claude-code-ide-mcp-` functions, which an update can break. | Use a public API if one appears |
| G5 | `ghostel`'s native module is a prebuilt download that `ghostel` does not check against a checksum. No RPM was found (December 2026), and Fedora 45's zig 0.16 is too old to build it. | On Fedora 46, which has zig 0.17, look for an RPM again, or package one built from source |
