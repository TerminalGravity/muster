DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
export XDG_CONFIG_HOME="$(mktemp -d)"; export XDG_STATE_HOME="$(mktemp -d)"
# point REPO_ROOTS at a throwaway dir with one clean repo
work="$(mktemp -d)"; mkdir -p "$XDG_CONFIG_HOME/muster"
( cd "$work" && git init -q r1 && cd r1 && git config user.email t@t && git config user.name t \
  && echo hi > a && git add a && git commit -qm init )
printf 'REPO_ROOTS=( "%s" )\n' "$work" > "$XDG_CONFIG_HOME/muster/config.sh"
# emit prints state with required keys
out=$(bash -c ". '$DIR/../lib/config.sh'; . '$DIR/../lib/platform.sh'; . '$DIR/../lib/render.sh'; . '$DIR/../lib/standup.sh'; run_standup emit")
assert_contains "REPOS_GREEN=" "$out" "emit prints REPOS_GREEN"
assert_contains "DISK_FREE_GB=" "$out" "emit prints DISK_FREE_GB"
assert_contains "FOCUS_OK=" "$out" "emit prints FOCUS_OK"
# state file written
assert_eq "1" "$([ -f "$XDG_STATE_HOME/muster/state.env" ] && echo 1 || echo 0)" "state.env written"
# the clean repo counts as green (>=1)
g=$(grep '^REPOS_GREEN=' "$XDG_STATE_HOME/muster/state.env" | cut -d= -f2)
assert_eq "1" "$([ "${g:-0}" -ge 1 ] && echo 1 || echo 0)" "clean repo counts as green ($g)"
# empty REPO_ROOTS under nounset must not crash
rc=$(bash -uc ". '$DIR/../lib/config.sh'; . '$DIR/../lib/platform.sh'; . '$DIR/../lib/render.sh'; . '$DIR/../lib/standup.sh'; REPO_ROOTS=(); run_standup emit >/dev/null 2>&1; echo \$?")
assert_eq "0" "$rc" "empty REPO_ROOTS under set -u does not crash"
finish
