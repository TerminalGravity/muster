DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
. "$DIR/../lib/platform.sh"
os=$(muster_os)
assert_contains "$os" "macos linux other" "muster_os returns a known value ($os)"
gb=$(disk_free_gb /)
case "$gb" in (''|*[!0-9]*) assert_eq "int" "nonint" "disk_free_gb is an integer";;
  (*) assert_eq "int" "int" "disk_free_gb returns integer ($gb)";; esac
# focus_available must succeed-or-fail cleanly (exit 0/1), never error
focus_available; rc=$?
assert_contains "$rc" "0 1" "focus_available exits 0 or 1 (got $rc)"
finish
