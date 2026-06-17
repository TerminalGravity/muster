#!/bin/sh
set -u
DIR=$(cd "$(dirname "$0")" && pwd)
status=0
for t in "$DIR"/*_test.sh; do
  [ -e "$t" ] || continue
  echo "== $(basename "$t") =="
  bash "$t" || status=1
done
[ "$status" -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $status
