# muster — TUI renderer (YAS-inspired, pure bash, zero dependencies).
# Sourced by shell-hook.sh (zsh), standup.sh (bash), and the `muster` command.
# Turns the cached key=value state file into a themed, box-drawn, truecolor card.
#
# Designed to run identically under bash 3.2 (macOS default) and zsh:
#   - no associative arrays, no `printf -v`, no `\u` escapes, no `${x^^}`
#   - all non-ASCII glyphs are built from UTF-8 hex bytes via printf '\xNN'
#
# Public entrypoint: render_card   (reads $MUSTER_STATE or $MUSTER_STATE_DIR/state.env)
# Honors env overrides: MUSTER_THEME, MUSTER_ICONS, MUSTER_MAX_WIDTH, MUSTER_STATE, MUSTER_STATE_DIR
# Fallback env vars: PERF_THEME, PERF_ICONS, PERF_MAX_WIDTH, PERF_STATE (for migration compat)

: "${MUSTER_STATE_DIR:=${STATE_DIR:-$HOME/.local/state/muster}}"

# --- color builder (24-bit truecolor) -----------------------------------------
_mkcolor() { printf '\033[38;2;%d;%d;%dm' "$1" "$2" "$3"; }

set_theme() {
  local t="${MUSTER_THEME:-${PERF_THEME:-${THEME:-claude-dark}}}"
  case "$t" in
    nord)
      C_fg=$(_mkcolor 216 222 233);  C_dim=$(_mkcolor 110 120 140)
      C_border=$(_mkcolor 76 86 106); C_ok=$(_mkcolor 163 190 140)
      C_warn=$(_mkcolor 235 203 139); C_bad=$(_mkcolor 191 97 106)
      C_accent=$(_mkcolor 136 192 208) ;;
    gruvbox)
      C_fg=$(_mkcolor 235 219 178);  C_dim=$(_mkcolor 146 131 116)
      C_border=$(_mkcolor 102 92 84); C_ok=$(_mkcolor 184 187 38)
      C_warn=$(_mkcolor 250 189 47);  C_bad=$(_mkcolor 251 73 52)
      C_accent=$(_mkcolor 254 128 25) ;;
    *) # claude-dark (default)
      C_fg=$(_mkcolor 220 220 220);  C_dim=$(_mkcolor 128 128 132)
      C_border=$(_mkcolor 88 88 100); C_ok=$(_mkcolor 152 195 121)
      C_warn=$(_mkcolor 229 192 123); C_bad=$(_mkcolor 224 108 117)
      C_accent=$(_mkcolor 217 119 87) ;;
  esac
  C_reset=$(printf '\033[0m')
  # Drop color when output isn't a terminal (e.g. LaunchAgent log) or NO_COLOR is set,
  # unless MUSTER_FORCE_COLOR is set. Box/glyphs still render; only the escapes go away.
  if { [ ! -t 1 ] || [ -n "${NO_COLOR:-}" ]; } && [ -z "${MUSTER_FORCE_COLOR:-}" ]; then
    C_fg=""; C_dim=""; C_border=""; C_ok=""; C_warn=""; C_bad=""; C_accent=""; C_reset=""
  fi
}

# --- glyphs (Nerd Font via UTF-8 hex bytes, with an ascii fallback) ------------
_perf_glyphs() {
  local mode="${MUSTER_ICONS:-${PERF_ICONS:-${ICONS:-nerd}}}"
  # box-drawing + gauge cells: standard Unicode, used in both modes
  BX_TL=$(printf '\xe2\x95\xad'); BX_TR=$(printf '\xe2\x95\xae')   # ╭ ╮
  BX_BL=$(printf '\xe2\x95\xb0'); BX_BR=$(printf '\xe2\x95\xaf')   # ╰ ╯
  BX_H=$(printf '\xe2\x94\x80');  BX_V=$(printf '\xe2\x94\x82')    # ─ │
  BAR_FULL=$(printf '\xe2\x96\xb0'); BAR_EMPTY=$(printf '\xe2\x96\xb1')  # ▰ ▱
  if [ "$mode" = "ascii" ]; then
    ICON_REPO="";  ICON_DISK="";  ICON_FOCUS="";  ICON_CLOCK=""
    ICON_W=0      # icons are empty strings in ascii mode (0 visible cells)
    DOT_FILL="*"
    BAR_FULL="#";  BAR_EMPTY="-"
    BX_TL="+"; BX_TR="+"; BX_BL="+"; BX_BR="+"; BX_H="-"; BX_V="|"
  else
    ICON_REPO=$(printf '\xee\x9c\xa5')   # nf-dev-git_branch
    ICON_DISK=$(printf '\xef\x82\xa0')   # nf-fa-hdd_o
    ICON_FOCUS=$(printf '\xef\x85\x80')  # nf-fa-bullseye
    ICON_CLOCK=$(printf '\xef\x80\x97')  # nf-fa-clock_o
    DOT_FILL=$(printf '\xef\x84\x91')    # nf-fa-circle
    ICON_W=1      # nerd font icons are single-cell glyphs
  fi
}

# --- geometry / responsive width ----------------------------------------------
_perf_geometry() {
  local cols="${COLUMNS:-0}"
  case "$cols" in (*[!0-9]*|'') cols=0 ;; esac
  [ "$cols" -le 0 ] && cols=$(tput cols 2>/dev/null || echo 80)
  case "$cols" in (*[!0-9]*|'') cols=80 ;; esac
  local max="${MUSTER_MAX_WIDTH:-${PERF_MAX_WIDTH:-60}}"
  WIDTH=$cols; [ "$WIDTH" -gt "$max" ] && WIDTH=$max
  [ "$WIDTH" -lt 28 ] && WIDTH=28
  IW=$(( WIDTH - 4 ))
  if   [ "$WIDTH" -ge 56 ]; then TIER=full;   GAUGE=10
  elif [ "$WIDTH" -ge 42 ]; then TIER=medium; GAUGE=8
  else                           TIER=narrow; GAUGE=6
  fi
}

# --- low-level helpers --------------------------------------------------------
_rep() { local s="$1" n="$2" out=""; while [ "$n" -gt 0 ]; do out="$out$s"; n=$((n-1)); done; printf '%s' "$out"; }

# colored gauge of `cells` width filled to `pct`%; visible width == cells
bar() {
  local pct="$1" cells="$2" role="$3" filled i out="" cf
  filled=$(( pct * cells / 100 ))
  [ "$filled" -gt "$cells" ] && filled=$cells
  [ "$filled" -lt 0 ] && filled=0
  case "$role" in ok) cf="$C_ok";; warn) cf="$C_warn";; bad) cf="$C_bad";; *) cf="$C_accent";; esac
  out="$cf"; i=0
  while [ "$i" -lt "$filled" ]; do out="$out$BAR_FULL"; i=$((i+1)); done
  out="$out$C_border"
  while [ "$i" -lt "$cells" ];  do out="$out$BAR_EMPTY"; i=$((i+1)); done
  printf '%s%s' "$out" "$C_reset"
}

# row buffer: track visible length separately from the escape-laden string
rc_reset() { _RC=""; _RL=0; }
rc_add() {  # text  visible_len  [color]
  local text="$1" vlen="$2" color="${3:-}"
  if [ -n "$color" ]; then _RC="$_RC$color$text$C_reset"; else _RC="$_RC$text"; fi
  _RL=$(( _RL + vlen ))
}

# --- box primitives -----------------------------------------------------------
box_top() {  # title  title_visible_len
  local title="$1" tlen="$2" d
  d=$(( WIDTH - 5 - tlen )); [ "$d" -lt 0 ] && d=0
  printf '%b%s%s %b%s %b%s%s%b\n' \
    "$C_border" "$BX_TL" "$BX_H" \
    "$C_accent" "$title" \
    "$C_border" "$(_rep "$BX_H" "$d")" "$BX_TR" "$C_reset"
}
box_bottom() {
  printf '%b%s%s%s%b\n' "$C_border" "$BX_BL" "$(_rep "$BX_H" $((WIDTH-2)))" "$BX_BR" "$C_reset"
}
box_row() {  # content  content_visible_len
  local content="$1" vlen="$2" pad
  pad=$(( IW - vlen ))
  [ "$pad" -lt 0 ] && pad=0
  printf '%b%s%b %s%*s %b%s%b\n' \
    "$C_border" "$BX_V" "$C_reset" \
    "$content" "$pad" "" \
    "$C_border" "$BX_V" "$C_reset"
}

# --- state loading (safe whitelist parse, no eval) ----------------------------
_perf_load_state() {
  local f="${MUSTER_STATE:-$MUSTER_STATE_DIR/state.env}" key val
  TS=""; REPOS_RED=""; REPOS_YELLOW=""; REPOS_GREEN=""
  DISK_FREE_GB=""; DISK_WARN_GB=40; DISK_OK_GB=80
  FOCUS_OK=0; FOCUS_PROD=0; FOCUS_TOTAL=0; FOCUS_PCT=0
  [ -f "$f" ] || return 1
  while IFS='=' read -r key val; do
    case "$key" in
      TS)           TS="$val" ;;
      REPOS_RED)    REPOS_RED="$val" ;;
      REPOS_YELLOW) REPOS_YELLOW="$val" ;;
      REPOS_GREEN)  REPOS_GREEN="$val" ;;
      DISK_FREE_GB) DISK_FREE_GB="$val" ;;
      DISK_WARN_GB) DISK_WARN_GB="$val" ;;
      DISK_OK_GB)   DISK_OK_GB="$val" ;;
      FOCUS_OK)     FOCUS_OK="$val" ;;
      FOCUS_PROD)   FOCUS_PROD="$val" ;;
      FOCUS_TOTAL)  FOCUS_TOTAL="$val" ;;
      FOCUS_PCT)    FOCUS_PCT="$val" ;;
    esac
  done < "$f"
  [ -n "$REPOS_RED" ] && [ -n "$DISK_FREE_GB" ]
}

_perf_fallback() {
  local f="$MUSTER_STATE_DIR/summary.txt"
  [ -f "$f" ] && cat "$f"
}

# --- main render --------------------------------------------------------------
render_card() {
  _perf_load_state || { _perf_fallback; return 0; }
  set_theme
  _perf_glyphs
  _perf_geometry

  # Title (drop timestamp in narrow tier to keep the border intact)
  local title="${MUSTER_TITLE:-Performance}"
  if [ "$TIER" != "narrow" ] && [ -n "$TS" ]; then
    title="$title $(printf '\xc2\xb7') $TS"
  fi
  box_top "$title" "${#title}"

  # --- repos row: colored dots for red / yellow / green counts ---
  rc_reset
  rc_add "$ICON_REPO" "$ICON_W" "$C_accent"; rc_add "  " 2
  rc_add "repos" 5 "$C_dim";                 rc_add "   " 3
  rc_add "$DOT_FILL" 1 "$C_bad";  rc_add " $REPOS_RED"    $((1+${#REPOS_RED}))    "$C_fg"; rc_add "   " 3
  rc_add "$DOT_FILL" 1 "$C_warn"; rc_add " $REPOS_YELLOW" $((1+${#REPOS_YELLOW})) "$C_fg"; rc_add "   " 3
  rc_add "$DOT_FILL" 1 "$C_ok";   rc_add " $REPOS_GREEN"  $((1+${#REPOS_GREEN}))  "$C_fg"
  box_row "$_RC" "$_RL"

  # --- disk row: gauge of free space vs the "ok" threshold ---
  local dpct drole
  dpct=$(( DISK_FREE_GB * 100 / DISK_OK_GB )); [ "$dpct" -gt 100 ] && dpct=100
  drole=ok
  [ "$DISK_FREE_GB" -lt "$DISK_OK_GB" ]   && drole=warn
  [ "$DISK_FREE_GB" -lt "$DISK_WARN_GB" ] && drole=bad
  rc_reset
  rc_add "$ICON_DISK" "$ICON_W" "$C_accent"; rc_add "  " 2
  rc_add "disk " 5 "$C_dim";         rc_add "  " 2
  rc_add "$(bar "$dpct" "$GAUGE" "$drole")" "$GAUGE"; rc_add "  " 2
  if [ "$TIER" = "full" ]; then
    rc_add "${DISK_FREE_GB} GB free" $((${#DISK_FREE_GB}+8)) "$C_fg"
  else
    rc_add "${DISK_FREE_GB}G" $((${#DISK_FREE_GB}+1)) "$C_fg"
  fi
  box_row "$_RC" "$_RL"

  # --- focus row: gauge of focus %, with prod/total detail in full tier ---
  rc_reset
  rc_add "$ICON_FOCUS" "$ICON_W" "$C_accent"; rc_add "  " 2
  rc_add "focus" 5 "$C_dim";          rc_add "  " 2
  if [ "$FOCUS_OK" = "1" ]; then
    local frole=ok
    [ "$FOCUS_PCT" -lt 60 ] && frole=warn
    [ "$FOCUS_PCT" -lt 35 ] && frole=bad
    rc_add "$(bar "$FOCUS_PCT" "$GAUGE" "$frole")" "$GAUGE"; rc_add "  " 2
    rc_add "${FOCUS_PCT}%" $((${#FOCUS_PCT}+1)) "$C_fg"
    if [ "$TIER" = "full" ]; then
      rc_add "  " 2
      rc_add "${FOCUS_PROD}m / ${FOCUS_TOTAL}m" $((${#FOCUS_PROD}+${#FOCUS_TOTAL}+5)) "$C_dim"
    fi
  else
    if [ "$TIER" = "full" ]; then
      rc_add "Screen Time unavailable" 23 "$C_dim"
    else
      rc_add "no data" 7 "$C_dim"
    fi
  fi
  box_row "$_RC" "$_RL"

  box_bottom
}
