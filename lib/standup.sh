# muster — daily scan engine. Source after config.sh, platform.sh, render.sh.
run_standup() {  # mode: full | quiet | emit
  local mode="${1:-full}"
  local TODAY NOW red=0 yellow=0 green=0 hygiene_rows="" stale_rows=""
  TODAY="$(date +%Y-%m-%d)"; NOW="$(date '+%Y-%m-%d %H:%M')"

  _scan_repo() {
    local repo="$1" name dirty unpushed last_ts last_rel days flag
    name="$(basename "$repo")"
    git -C "$repo" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return
    dirty=$(git -C "$repo" status --porcelain 2>/dev/null | wc -l | tr -d ' ')
    unpushed=$(git -C "$repo" rev-list --count '@{u}..' 2>/dev/null || echo "-")
    last_ts=$(git -C "$repo" log -1 --format=%ct 2>/dev/null)
    last_rel=$(git -C "$repo" log -1 --format=%cr 2>/dev/null)
    [ -z "$last_ts" ] && return
    days=$(( ( $(date +%s) - last_ts ) / 86400 ))
    flag="green"
    if [ "$dirty" -ge "$DIRTY_RED" ]; then flag=red; red=$((red+1))
    elif [ "$dirty" -gt 0 ] || { [ "$unpushed" != "-" ] && [ "$unpushed" -gt 0 ]; }; then flag=yellow; yellow=$((yellow+1))
    else green=$((green+1)); fi
    hygiene_rows="$hygiene_rows| $flag | $name | $dirty | $unpushed | $last_rel |
"
    if [ "$days" -ge "$STALE_DAYS" ] && [ "$dirty" -gt 0 ]; then
      stale_rows="$stale_rows- **$name** — $dirty dirty files, untouched ${days}d → finish / commit / archive
"
    fi
  }

  local root repo
  for root in "${REPO_ROOTS[@]:-}"; do
    [ -n "$root" ] || continue
    [ -d "$root" ] || continue
    for repo in "$root"/*/; do
      [ -d "${repo}.git" ] && _scan_repo "${repo%/}"
    done
  done

  # --- machine health (cross-platform) ---
  local free_gb load
  free_gb=$(disk_free_gb /); [ -z "$free_gb" ] && free_gb=0
  load=$(uptime 2>/dev/null | sed 's/.*load average[s]*: //')

  # --- focus (macOS Screen Time only) ---
  local total_min=0 prod_min=0 distract_min=0 focus_pct=0 focus_ok=0 usage app m classified
  if focus_available; then
    focus_ok=1
    usage=$(sqlite3 "$KNOWLEDGE_DB" "
      SELECT ZVALUESTRING, CAST(ROUND(SUM(ZENDDATE-ZSTARTDATE)/60.0) AS INT)
      FROM ZOBJECT WHERE ZSTREAMNAME='/app/usage'
        AND datetime(ZSTARTDATE+978307200,'unixepoch','localtime') >= datetime('now','localtime','start of day')
      GROUP BY ZVALUESTRING ORDER BY 2 DESC;" 2>/dev/null)
    while IFS='|' read -r app m; do
      [ -z "$app" ] && continue; [ -z "$m" ] && m=0
      total_min=$((total_min + m))
      if printf '%s' "$app" | grep -qE "$PRODUCTIVE_BUNDLES"; then prod_min=$((prod_min + m))
      elif printf '%s' "$app" | grep -qE "$DISTRACTION_BUNDLES"; then distract_min=$((distract_min + m)); fi
    done <<EOF
$usage
EOF
    classified=$((prod_min + distract_min))
    [ "$classified" -gt 0 ] && focus_pct=$(( prod_min * 100 / classified ))
  fi

  # --- write state ---
  mkdir -p "$STATE_DIR"
  {
    printf 'TS=%s\n'           "$(date '+%m-%d %H:%M')"
    printf 'REPOS_RED=%s\n'    "$red"
    printf 'REPOS_YELLOW=%s\n' "$yellow"
    printf 'REPOS_GREEN=%s\n'  "$green"
    printf 'DISK_FREE_GB=%s\n' "$free_gb"
    printf 'DISK_WARN_GB=%s\n' "$DISK_FREE_WARN_GB"
    printf 'DISK_OK_GB=%s\n'   "$DISK_FREE_OK_GB"
    printf 'FOCUS_OK=%s\n'     "$focus_ok"
    printf 'FOCUS_PROD=%s\n'   "$prod_min"
    printf 'FOCUS_TOTAL=%s\n'  "$total_min"
    printf 'FOCUS_PCT=%s\n'    "$focus_pct"
  } > "$STATE_DIR/state.env"
  printf '── muster · %s ──\n🔴 %s  🟡 %s  🟢 %s | disk: %sGB | focus: %s%%\n' \
    "$NOW" "$red" "$yellow" "$green" "$free_gb" "$focus_pct" > "$STATE_DIR/summary.txt"

  # --- emit: print raw state, stop ---
  if [ "$mode" = "emit" ]; then cat "$STATE_DIR/state.env"; return 0; fi

  # --- render to stdout ---
  if type render_card >/dev/null 2>&1; then render_card; else cat "$STATE_DIR/summary.txt"; fi
  [ -n "$stale_rows" ] && { echo "Stale work rotting:"; printf '%s' "$stale_rows"; }
  [ "$mode" = "quiet" ] && return 0

  # --- markdown note ---
  mkdir -p "$STANDUP_DIR"
  {
    printf '# Standup — %s\n\n> Generated %s.\n\n## 🎯 The one thing\n-\n\n' "$TODAY" "$NOW"
    printf '## 📊 Commit & ship discipline\n| | repo | dirty | unpushed | last commit |\n|---|---|---|---|---|\n%s\n' "$hygiene_rows"
    [ -n "$stale_rows" ] && printf '## ⚠️ Stale work\n%s\n' "$stale_rows"
    printf '## 🖥️ Machine\n- Disk: %s GB free\n- Load: %s\n' "$free_gb" "$load"
  } > "$STANDUP_DIR/$TODAY.md"

  # --- notify (optional) ---
  if [ "$mode" = "full" ] && notifier_available; then
    terminal-notifier -title "muster $TODAY" \
      -message "🔴 $red 🟡 $yellow 🟢 $green · ${free_gb}GB · focus ${focus_pct}%" 2>/dev/null
  fi
}
