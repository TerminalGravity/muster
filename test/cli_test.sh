DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
export XDG_CONFIG_HOME="$(mktemp -d)"; export XDG_STATE_HOME="$(mktemp -d)"
M="$DIR/../bin/muster"; chmod +x "$M"
assert_contains "muster" "$("$M" version)" "version prints name"
"$M" emit >/dev/null 2>&1; assert_eq "0" "$?" "emit exits 0"
assert_contains "REPOS_GREEN=" "$("$M" emit)" "emit yields state"
"$M" frobnicate >/dev/null 2>&1; assert_eq "2" "$?" "unknown subcommand exits 2"
finish
