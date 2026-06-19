#!/bin/sh
# muster installer. Non-destructive; idempotent.
set -eu
SRC="$(cd "$(dirname "$0")" && pwd)"
: "${MUSTER_HOME:=${XDG_DATA_HOME:-$HOME/.local/share}/muster}"
: "${XDG_CONFIG_HOME:=$HOME/.config}"
# pick rc file (override with MUSTER_RC for tests)
if [ -n "${MUSTER_RC:-}" ]; then RC="$MUSTER_RC"
elif [ -n "${ZSH_VERSION:-}" ] || [ "$(basename "${SHELL:-}")" = zsh ]; then RC="$HOME/.zshrc"
else RC="$HOME/.bashrc"; fi

mkdir -p "$(dirname "$MUSTER_HOME")"
rm -rf "$MUSTER_HOME"; ln -s "$SRC" "$MUSTER_HOME"
chmod +x "$MUSTER_HOME/bin/muster" 2>/dev/null || true

mkdir -p "$XDG_CONFIG_HOME/muster"
[ -f "$XDG_CONFIG_HOME/muster/config.sh" ] || cp "$SRC/config.sh.example" "$XDG_CONFIG_HOME/muster/config.sh"

if ! grep -q '>>> muster >>>' "$RC" 2>/dev/null; then
  {
    echo '# >>> muster >>>'
    echo "export MUSTER_HOME=\"$MUSTER_HOME\""
    echo 'export PATH="$MUSTER_HOME/bin:$PATH"'
    echo '. "$MUSTER_HOME/shell/hook.sh"'
    echo '# <<< muster <<<'
  } >> "$RC"
fi
echo "muster installed. Open a new terminal or: source $RC"
echo "Optional scheduling: see $SRC/templates/ (launchd on macOS, cron on Linux)."
