# muster — weekly safe space reclamation. Source after platform.sh.
run_weekly() {  # mode: apply | dry-run
  local mode="${1:-apply}" before after reclaimed
  before=$(disk_free_gb /)
  _do() { # describe-or-run a command
    if [ "$mode" = "dry-run" ]; then printf 'would: %s\n' "$*"; else eval "$@" >/dev/null 2>&1 || true; fi
  }
  command -v brew >/dev/null 2>&1 && _do "brew cleanup -s --prune=all"
  command -v pnpm >/dev/null 2>&1 && _do "pnpm store prune"
  command -v npm  >/dev/null 2>&1 && _do "npm cache clean --force"
  _do "rm -rf \"$HOME/Library/Caches/ms-playwright\""
  _do "find \"$HOME/Library/Caches\" -type f -atime +30 -delete"
  if [ "$mode" = "dry-run" ]; then return 0; fi
  after=$(disk_free_gb /); reclaimed=$(( after - before ))
  printf 'Reclaimed ~%sGB · %sGB free\n' "$reclaimed" "$after"
  notifier_available && terminal-notifier -title "muster weekly" -message "Reclaimed ~${reclaimed}GB · ${after}GB free" 2>/dev/null
}
