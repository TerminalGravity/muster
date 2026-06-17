# muster — configuration: built-in defaults, then user override, then env.
_cfg_home="${XDG_CONFIG_HOME:-$HOME/.config}/muster"
_state_home="${XDG_STATE_HOME:-$HOME/.local/state}/muster"

# --- capture env values before defaults clobber them ---
_env_max_width="${MUSTER_MAX_WIDTH:-}"

# --- defaults ---
REPO_ROOTS=( "$HOME/Developer" "$HOME/Projects" )
MUSTER_HOSTS=( )                      # SSH aliases for `muster --all`; localhost implicit
STATE_DIR="$_state_home"
STANDUP_DIR="$_state_home/standup"
DIRTY_RED=50
STALE_DAYS=30
DISK_FREE_WARN_GB=40
DISK_FREE_OK_GB=80
PRODUCTIVE_BUNDLES="cmuxterm|com.apple.Terminal|iTerm|ghostty|VSCode|dt.Xcode|JetBrains|sublimetext|zed|nvim|github.atom|figma"
DISTRACTION_BUNDLES="Discord|MobileSMS|BlueBubbles|twitter|youtube|netflix|spotify|reddit|instagram|tiktok|torbrowser|steam"
THEME="claude-dark"
ICONS="nerd"
MUSTER_MAX_WIDTH=60

# --- user override file ---
[ -f "$_cfg_home/config.sh" ] && . "$_cfg_home/config.sh"

# --- env wins (read MUSTER_*, fall back to legacy PERF_* for one release) ---
THEME="${MUSTER_THEME:-${PERF_THEME:-$THEME}}"
ICONS="${MUSTER_ICONS:-${PERF_ICONS:-$ICONS}}"
MUSTER_MAX_WIDTH="${_env_max_width:-${PERF_MAX_WIDTH:-$MUSTER_MAX_WIDTH}}"

mkdir -p "$STATE_DIR" "$STANDUP_DIR" 2>/dev/null || true
