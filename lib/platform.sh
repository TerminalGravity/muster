# muster — OS detection and capability probes. No side effects.
muster_os() {
  case "$(uname -s 2>/dev/null)" in
    Darwin) printf 'macos' ;;
    Linux)  printf 'linux' ;;
    *)      printf 'other' ;;
  esac
}

# macOS Screen Time DB; focus metrics only available when readable.
: "${KNOWLEDGE_DB:=$HOME/Library/Application Support/Knowledge/knowledgeC.db}"
focus_available() {
  [ "$(muster_os)" = "macos" ] || return 1
  [ -r "$KNOWLEDGE_DB" ] || return 1
  command -v sqlite3 >/dev/null 2>&1 || return 1
  sqlite3 "$KNOWLEDGE_DB" "SELECT 1 FROM ZOBJECT LIMIT 1;" >/dev/null 2>&1
}

notifier_available() { command -v terminal-notifier >/dev/null 2>&1; }

disk_free_gb() { # path -> integer GB free
  local p="${1:-/}"
  if [ "$(muster_os)" = "macos" ]; then
    df -g "$p" 2>/dev/null | awk 'NR==2{print $4}'
  else
    # Linux: -BG prints like "42G"; strip the suffix
    df -BG "$p" 2>/dev/null | awk 'NR==2{gsub(/[Gg]/,"",$4); print $4}'
  fi
}
