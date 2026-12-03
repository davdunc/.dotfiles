# shellcheck shell=bash
# Shell-only dev hooks. PATH/GOPATH/EDITOR live in ~/.config/environment.d/50-dev.conf.
# Fallback for sessions that skip environment.d (e.g. SSH logins): add paths only if missing.
for d in "$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/go/bin"; do
  case ":$PATH:" in *":$d:"*) ;; *) PATH="$d:$PATH" ;; esac
done
export PATH GOPATH="${GOPATH:-$HOME/go}"
export EDITOR="${EDITOR:-emacs -nw}" VISUAL="${VISUAL:-emacs -nw}"
export COLORTERM=truecolor

command -v fnm >/dev/null && eval "$(fnm env --use-on-cd --shell bash 2>/dev/null)"
command -v direnv >/dev/null && eval "$(direnv hook bash)"

# newlaptop-version: what setup-workstation.sh last applied here vs. the repo checkout.
# The stamp file records where the newlaptop checkout is (repo=); older
# stamps lack it, so fall back to the usual clone location.
newlaptop-version() {
  local stamp="$HOME/.local/share/newlaptop/applied"
  # shellcheck disable=SC1090,SC2154  # vars come from the stamp file
  (
    repo="$HOME/Projects/newlaptop"
    [ -f "$stamp" ] && . "$stamp"
    echo "repo:    $(cat "$repo/VERSION" 2>/dev/null || echo '?') ($(git -C "$repo" describe --tags --always --dirty 2>/dev/null)) at $repo"
    if [ -f "$stamp" ]; then
      echo "applied: $version ($build) on $host at $date"
    else
      echo "applied: not recorded (run setup-workstation.sh)"
    fi
  )
}
