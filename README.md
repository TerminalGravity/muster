# muster

A dev-standup card for your terminal. One glance tells you where your repos,
your machine, and your focus stand — locally or across every host you SSH into.
Pure bash/zsh, zero hard dependencies, non-destructive install.

```text
+- Performance · 06-19 15:56 ------------------------------+
|   repos   * 1   * 9   * 32                               |
|   disk   ########--  71 GB free                          |
|   focus  ----------  1%  1m / 98m                        |
+----------------------------------------------------------+
```

> Shown with `MUSTER_ICONS=ascii NO_COLOR=1`. The default uses 24-bit color and
> Nerd Font glyphs. Repos read **red · yellow · green** = at-risk · needs
> attention · clean. Disk and focus are filled gauges.

## Install

```sh
git clone https://github.com/TerminalGravity/muster.git
cd muster
./install.sh
```

`install.sh` is idempotent and non-destructive: it symlinks the repo into
`~/.local/share/muster`, seeds `~/.config/muster/config.sh` from the example
(only if absent), and appends a single guarded block to your shell rc:

```sh
# >>> muster >>>
export MUSTER_HOME="$HOME/.local/share/muster"
export PATH="$MUSTER_HOME/bin:$PATH"
. "$MUSTER_HOME/shell/hook.sh"
# <<< muster <<<
```

Open a new terminal (or `source ~/.zshrc`) and the card greets you on startup,
refreshing in the background when the cache is older than 12h.

## Usage

| Command | What it does |
|---|---|
| `muster` | Show the cached card (scans once if no cache exists) |
| `muster refresh` | Rescan quietly and update the cache |
| `muster standup` | Full scan + daily markdown note + desktop notification |
| `muster weekly [--dry-run]` | Maintenance sweep; `--dry-run` only describes actions |
| `muster --all` | Roll call: render localhost + every configured host |
| `muster --host <h>` | Render one remote host's card over SSH |
| `muster emit` | Print machine-readable state (used by remote collection) |
| `muster hosts` | List configured hosts |
| `muster version` | Print version |

Flags: `--theme <claude-dark|nord|gruvbox>`, `--icons <nerd|ascii>`, `--no-color`.

`perf` is provided as an alias for `muster` (muscle-memory from the prior tool).

## Configuration

Edit `~/.config/muster/config.sh` (env vars take precedence over the file):

```sh
REPO_ROOTS=( "$HOME/Developer" "$HOME/Projects" )  # where to scan for git repos
MUSTER_HOSTS=( rusty sable )                        # SSH aliases for `muster --all`
THEME=claude-dark                                   # claude-dark | nord | gruvbox
ICONS=nerd                                          # nerd | ascii
MUSTER_MAX_WIDTH=60
DIRTY_RED=50                                         # dirty-file count that turns a repo red
DISK_FREE_WARN_GB=40
DISK_FREE_OK_GB=80
```

## Remote sessions

`muster --all` pulls state from each host over SSH (`ssh <host> muster emit`)
and renders every card locally. Hosts are collected independently with a short
connect timeout — an unreachable host shows an error row instead of hanging or
failing the roll call. Each host just needs `muster` on its `PATH`.

## Scheduling

Templates live in `templates/`:

- **macOS (launchd):** copy `templates/launchd/*.plist` into `~/Library/LaunchAgents/`
  and `launchctl load` them — daily `standup` at 08:00, weekly maintenance Sundays 09:00.
- **Linux (cron):** `crontab templates/cron/muster.cron` for the same schedule.

## Claude Code plugin

`plugin/` packages muster as a Claude Code plugin (`marketplace.json` + a
`muster` skill), so Claude Code can discover the command and show your standup
on request.

## Uninstall

```sh
./uninstall.sh           # removes the guarded rc block + symlink; keeps config & state
./uninstall.sh --purge   # also removes ~/.local/state/muster
```

## Notes

- Default glyphs require a [Nerd Font](https://www.nerdfonts.com/); otherwise run
  with `MUSTER_ICONS=ascii` (or set `ICONS=ascii` in your config).
- Focus stats use macOS Screen Time and degrade gracefully to a neutral row on
  Linux or when unavailable. Nothing is ever deleted without `weekly`/`--purge`.

## Roadmap

- **v2 — config authoring.** A front door for `config.sh` instead of hand-editing:
  `muster init` / `muster config` (interactive wizard that auto-detects repo roots
  and prompts for hosts, theme, and thresholds), `muster config edit` (open in
  `$EDITOR`), and `muster config check` (validate and print the effective merged
  values from defaults → file → env).
- **v3 — Mac companion.** A native SwiftUI menu-bar app: renders the card in a
  dropdown on its own timer, reads Screen Time directly for more reliable focus
  data, and fires native notifications for `standup`/`weekly`. The CLI stays the
  source of truth — the app calls `muster emit` and renders, so they never diverge.

## License

MIT © 2026 Jack Felke
