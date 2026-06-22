#!/bin/bash
DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
# isolate XDG so the test never reads the developer's real config
export XDG_CONFIG_HOME="$(mktemp -d)"; export XDG_STATE_HOME="$(mktemp -d)"

# default theme
. "$DIR/../lib/config.sh"
assert_eq "claude-dark" "$THEME" "default theme is claude-dark"

# reset and test user override file wins
unset THEME ICONS MUSTER_MAX_WIDTH STATE_DIR STANDUP_DIR
mkdir -p "$XDG_CONFIG_HOME/muster"
printf 'THEME=nord\n' > "$XDG_CONFIG_HOME/muster/config.sh"
. "$DIR/../lib/config.sh"
assert_eq "nord" "$THEME" "user config overrides default"

# reset and test env wins over file
unset THEME ICONS MUSTER_MAX_WIDTH STATE_DIR STANDUP_DIR
export MUSTER_THEME=gruvbox
. "$DIR/../lib/config.sh"
assert_eq "gruvbox" "$THEME" "MUSTER_THEME env overrides file"

# reset and test state dir resolves under XDG_STATE_HOME
unset THEME ICONS MUSTER_MAX_WIDTH STATE_DIR STANDUP_DIR
unset MUSTER_THEME
. "$DIR/../lib/config.sh"
assert_contains "$XDG_STATE_HOME" "$STATE_DIR" "STATE_DIR under XDG_STATE_HOME"

# reset and test MUSTER_MAX_WIDTH env overrides file
unset THEME ICONS MUSTER_MAX_WIDTH STATE_DIR STANDUP_DIR
printf 'MUSTER_MAX_WIDTH=70\n' > "$XDG_CONFIG_HOME/muster/config.sh"
( MUSTER_MAX_WIDTH=120; export MUSTER_MAX_WIDTH; . "$DIR/../lib/config.sh"
  assert_eq "120" "$MUSTER_MAX_WIDTH" "MUSTER_MAX_WIDTH env overrides file" )

finish
