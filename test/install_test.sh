#!/bin/bash
# Test install.sh / uninstall.sh — non-destructive, idempotent, guarded block.
DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
fakehome="$(mktemp -d)"; rc="$fakehome/.zshrc"; touch "$rc"
repo="$(cd "$DIR/.." && pwd)"
HOME="$fakehome" MUSTER_RC="$rc" MUSTER_HOME="$fakehome/share/muster" bash "$repo/install.sh" >/dev/null 2>&1
assert_contains ">>> muster >>>" "$(cat "$rc")" "install appends guarded hook block"
assert_eq "1" "$([ -x "$fakehome/share/muster/bin/muster" ] && echo 1 || echo 0)" "muster bin linked & executable"
assert_eq "1" "$([ -f "$fakehome/.config/muster/config.sh" ] && echo 1 || echo 0)" "config seeded"
# uninstall removes only the block, leaves a user sentinel line intact
echo 'export USER_SENTINEL=1' >> "$rc"
HOME="$fakehome" MUSTER_RC="$rc" MUSTER_HOME="$fakehome/share/muster" bash "$repo/uninstall.sh" >/dev/null 2>&1
assert_contains "USER_SENTINEL" "$(cat "$rc")" "uninstall leaves user lines"
case "$(cat "$rc")" in (*">>> muster >>>"*) echo BAD;; (*) echo CLEAN;; esac | {
  read r; assert_eq "CLEAN" "$r" "uninstall removes the muster block"; }
finish
