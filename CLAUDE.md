# .dotfiles

Editor, shell and Claude Code configuration for Fedora workstations.

- Read `docs/SPEC.md` before changing anything. Follow its fixed rules, and update it in
  the same commit when behaviour changes. `README.org` is the how-to for people; keep both
  in step.
- This repo is public. Don't add secrets, private host names or account details.
- File locations are defined only in the `Makefile`. Add new files to its `LINKS`, not to
  a script elsewhere.
- Don't run `make install` or `make claude` against the real home directory: the user runs
  those. `make check` and `make diff` are safe. Test the rest with a temporary `HOME`, as
  shown in the spec.
- Never symlink `claude/settings.json` into place or remove its deny rules.
- Run the checks under "How to verify" in the spec before saying a change is done.
