#!/bin/bash
# Test shell/hook.sh — greeting, muster/perf functions, stale detection
DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
export MUSTER_HOME="$(cd "$DIR/.." && pwd)"

# sourcing defines the functions
bash -c "MUSTER_HOME='$MUSTER_HOME'; . '$DIR/../shell/hook.sh'; type muster >/dev/null 2>&1 && type perf >/dev/null 2>&1 && echo DEFINED" | {
  read r; assert_eq "DEFINED" "${r:-}" "hook defines muster and perf functions"; }

# staleness: a 0-epoch mtime file is stale; a fresh file is not
old="$(mktemp)"; touch -t 200001010000 "$old"; new="$(mktemp)"
bash -c ". '$DIR/../shell/hook.sh'; _muster_stale '$old' && echo STALE" | { read r; assert_eq "STALE" "${r:-}" "old file is stale"; }
bash -c ". '$DIR/../shell/hook.sh'; _muster_stale '$new' || echo FRESH" | { read r; assert_eq "FRESH" "${r:-}" "new file is not stale"; }
finish
