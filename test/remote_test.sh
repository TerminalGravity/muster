DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
# Provide a fake `muster` on PATH that emits a fixed state, and a fake `ssh`
bindir="$(mktemp -d)"
cat > "$bindir/muster" <<'EOF'
#!/bin/sh
[ "$1" = emit ] && printf 'TS=x\nREPOS_RED=0\nREPOS_YELLOW=0\nREPOS_GREEN=3\nDISK_FREE_GB=88\nDISK_WARN_GB=40\nDISK_OK_GB=80\nFOCUS_OK=0\nFOCUS_PROD=0\nFOCUS_TOTAL=0\nFOCUS_PCT=0\n'
EOF
cat > "$bindir/ssh" <<'EOF'
#!/bin/sh
# Skip ssh option flags (-o key, -p port, etc.), then treat next arg as host
while [ $# -gt 0 ]; do
  case "$1" in
    -o|-p|-i|-l) shift 2 ;;
    -*) shift ;;
    *) break ;;
  esac
done
# $1=host, remaining $@ is the remote command
host="$1"; shift
[ "$host" = good ] && exec "$@"
echo "ssh: connect to host $host port 22: No route" >&2; exit 255
EOF
chmod +x "$bindir/muster" "$bindir/ssh"
export PATH="$bindir:$PATH"
. "$DIR/../lib/remote.sh"
# localhost collects via local muster emit
loc=$(remote_collect localhost)
assert_contains "REPOS_GREEN=3" "$loc" "localhost emits state"
# good host collects via ssh
good=$(remote_collect good)
assert_contains "REPOS_GREEN=3" "$good" "reachable host emits via ssh"
# bad host returns an error sentinel, never hangs/fails the caller
bad=$(remote_collect down)
assert_contains "__MUSTER_ERR__" "$bad" "unreachable host yields error sentinel"
finish
