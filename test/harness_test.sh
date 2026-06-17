DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
assert_eq "abc" "abc" "assert_eq matches equal strings"
assert_contains "ell" "hello" "assert_contains finds substring"
assert_eq "5" "$(vwidth "$(printf '\033[31mhello\033[0m')")" "vwidth strips ANSI and counts 5"
finish
