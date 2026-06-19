#!/bin/sh
# muster uninstaller. Removes the guarded rc block (and state with --purge).
set -eu
: "${MUSTER_HOME:=${XDG_DATA_HOME:-$HOME/.local/share}/muster}"
RC="${MUSTER_RC:-$HOME/.zshrc}"; [ -f "$RC" ] || RC="$HOME/.bashrc"
if [ -f "$RC" ]; then
  # delete the guarded block in place (portable sed)
  tmp="$(mktemp)"
  sed '/# >>> muster >>>/,/# <<< muster <<</d' "$RC" > "$tmp" && mv "$tmp" "$RC"
fi
rm -f "$MUSTER_HOME"   # remove the symlink only
if [ "${1:-}" = "--purge" ]; then rm -rf "${XDG_STATE_HOME:-$HOME/.local/state}/muster"; fi
echo "muster uninstalled (config/state kept unless --purge)."
