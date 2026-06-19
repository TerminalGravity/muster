# muster — shell greeting. Source from ~/.zshrc or ~/.bashrc.
: "${MUSTER_HOME:=$HOME/.local/share/muster}"
: "${MUSTER_STATE_DIR:=${XDG_STATE_HOME:-$HOME/.local/state}/muster}"

_muster_stale() { # file -> 0 if older than 12h (43200s) or missing
  local f="$1" now mtime
  now=$(date +%s)
  mtime=$(stat -f %m "$f" 2>/dev/null || stat -c %Y "$f" 2>/dev/null || echo 0)
  [ $(( now - mtime )) -gt 43200 ]
}

_muster_greet() {
  case $- in (*i*) : ;; (*) return ;; esac   # interactive only
  local state="$MUSTER_STATE_DIR/state.env"
  if [ -f "$MUSTER_HOME/lib/render.sh" ] && [ -f "$state" ]; then
    MUSTER_STATE_DIR="$MUSTER_STATE_DIR" source "$MUSTER_HOME/lib/render.sh" 2>/dev/null
    render_card 2>/dev/null || { [ -f "$MUSTER_STATE_DIR/summary.txt" ] && cat "$MUSTER_STATE_DIR/summary.txt"; }
  elif [ -f "$MUSTER_STATE_DIR/summary.txt" ]; then
    cat "$MUSTER_STATE_DIR/summary.txt"
  fi
  if _muster_stale "$state"; then ( "$MUSTER_HOME/bin/muster" refresh >/dev/null 2>&1 & ) 2>/dev/null; fi
}

muster() { "$MUSTER_HOME/bin/muster" "$@"; }
perf()   { "$MUSTER_HOME/bin/muster" "$@"; }

_muster_greet
