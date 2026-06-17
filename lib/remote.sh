# muster — pull-over-SSH multi-host. No daemon, no shared store.
remote_collect() {  # host -> state.env text, or "__MUSTER_ERR__ <host> <reason>"
  local host="$1" out
  if [ "$host" = localhost ]; then
    out=$(muster emit 2>/dev/null) || { printf '__MUSTER_ERR__ %s local-emit-failed\n' "$host"; return 0; }
  else
    out=$(ssh -o ConnectTimeout=5 -o BatchMode=yes "$host" muster emit 2>/dev/null) \
      || { printf '__MUSTER_ERR__ %s unreachable-or-not-installed\n' "$host"; return 0; }
  fi
  case "$out" in (*REPOS_GREEN=*) printf '%s\n' "$out" ;;
    (*) printf '__MUSTER_ERR__ %s no-state\n' "$host" ;; esac
}

remote_render_host() {  # host
  local host="$1" state tmp
  state=$(remote_collect "$host")
  case "$state" in
    (__MUSTER_ERR__*) printf '  %-12s %s\n' "$host" "${state#__MUSTER_ERR__ $host }" ;;
    (*) tmp=$(mktemp); printf '%s\n' "$state" > "$tmp"
        ( MUSTER_STATE="$tmp" MUSTER_TITLE="$host" render_card ); rm -f "$tmp" ;;
  esac
}

remote_all() {  # render localhost + MUSTER_HOSTS
  local h
  remote_render_host localhost
  for h in "${MUSTER_HOSTS[@]:-}"; do
    [ -n "$h" ] && remote_render_host "$h"
  done
}
