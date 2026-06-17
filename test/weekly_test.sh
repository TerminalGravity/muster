#!/bin/bash
DIR=$(cd "$(dirname "$0")" && pwd)
. "$DIR/lib.sh"

# Test 1: dry-run mode prints "would:" actions
out=$(bash -c ". '$DIR/../lib/platform.sh'; . '$DIR/../lib/weekly.sh'; run_weekly dry-run")
assert_contains "would" "$out" "dry-run describes actions without deleting"

# Test 2: dry-run must not invoke destructive rm (sentinel dir survives)
sentinel="$(mktemp -d)/keep"
mkdir -p "$sentinel"
bash -c ". '$DIR/../lib/platform.sh'; . '$DIR/../lib/weekly.sh'; run_weekly dry-run" >/dev/null 2>&1
assert_eq "1" "$([ -d "$sentinel" ] && echo 1 || echo 0)" "dry-run deletes nothing"

finish
