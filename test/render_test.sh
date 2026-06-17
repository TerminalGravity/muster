DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
fix=$(mktemp)
cat > "$fix" <<'EOF'
TS=06-17 14:22
REPOS_RED=1
REPOS_YELLOW=9
REPOS_GREEN=12
DISK_FREE_GB=52
DISK_WARN_GB=40
DISK_OK_GB=80
FOCUS_OK=1
FOCUS_PROD=71
FOCUS_TOTAL=129
FOCUS_PCT=71
EOF
check_tier() { # cols expected_width mode
  local cols="$1" w="$2" mode="$3" out line
  out=$(MUSTER_STATE="$fix" COLUMNS="$cols" MUSTER_ICONS="$mode" MUSTER_FORCE_COLOR=1 \
        bash -c "source '$DIR/../lib/render.sh'; render_card")
  printf '%s\n' "$out" | while IFS= read -r line; do
    vw=$(vwidth "$line")
    [ "$vw" = "$w" ] || { echo "BADROW $mode/$cols want $w got $vw"; }
  done
}
# assert no BADROW lines across tiers and icon modes
bad=$( { check_tier 80 60 nerd; check_tier 50 50 nerd; check_tier 40 40 nerd;
         check_tier 80 60 ascii; } | grep -c BADROW )
assert_eq "0" "$bad" "all rows match box width across tiers and icon modes"
# graceful degradation: missing state -> exit 0, no crash
MUSTER_STATE="/nope/none.env" bash -c "source '$DIR/../lib/render.sh'; render_card" >/dev/null 2>&1
assert_eq "0" "$?" "missing state exits 0 (graceful)"
finish
