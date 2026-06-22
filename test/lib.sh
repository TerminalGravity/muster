# Minimal POSIX test helpers. Source from each *_test.sh; call `finish` at end.
: "${T_RUN:=0}"; : "${T_FAIL:=0}"
assert_eq() { # expected actual msg
  T_RUN=$((T_RUN+1))
  if [ "$1" = "$2" ]; then printf '  ok: %s\n' "$3"
  else T_FAIL=$((T_FAIL+1)); printf '  FAIL: %s\n    expected: [%s]\n    actual:   [%s]\n' "$3" "$1" "$2"; fi
}
assert_contains() { # needle haystack msg
  T_RUN=$((T_RUN+1))
  case "$2" in (*"$1"*) printf '  ok: %s\n' "$3" ;;
    (*) T_FAIL=$((T_FAIL+1)); printf '  FAIL: %s (missing [%s])\n' "$3" "$1" ;; esac
}
vwidth() { printf '%s' "$1" | perl -CSD -pe 's/\e\[[0-9;]*m//g' | perl -CSD -ne 'chomp; print length($_)'; }
finish() { [ "$T_FAIL" -eq 0 ] && { printf 'PASS (%s checks)\n' "$T_RUN"; exit 0; } || { printf 'FAILED (%s/%s)\n' "$T_FAIL" "$T_RUN"; exit 1; }; }
