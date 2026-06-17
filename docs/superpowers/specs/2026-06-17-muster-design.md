# muster — Design Spec

*Date: 2026-06-17 · Status: approved design, pre-implementation*

## Context

A working "performance system" already lives loose in `~/.claude/performance/`: a daily
git-accountability + machine-health + Screen-Time-focus scan (`standup.sh`), a weekly
disk-hygiene job (`weekly.sh`), a shared config (`config.sh`), and a newly built
YAS-inspired TUI renderer (`lib-render.sh`) that draws a themed, box-drawn, truecolor
"performance card" as the shell greeting (`shell-hook.sh`), plus an on-demand `perf`
command. It is macOS-only, wired by hand into `~/.zshrc`, and not under version control.

The goal of this project is to give that system a real home and turn it into a
**shareable tool for terminal users**: version-controlled, installable, cross-platform
(graceful degradation off macOS), and distributable both as a shell-native CLI and as a
Claude Code plugin. The name is **`muster`** — a standup is a roll call (a muster), and
`muster --all` musters every machine you own.

This spec covers **v1** (repackage + portability + remote sessions + CC plugin). An
**agent layer** is explicitly deferred to the roadmap.

## Goals / Non-goals

**Goals (v1)**
- Extract the existing scripts into a clean, installable repo with no behavior loss.
- Shell-native: works in bash (≥3.2) and zsh, in any terminal, local or over SSH.
- Cross-platform graceful degradation: git/disk/load work on Linux; Screen-Time focus
  shows `n/a` where unavailable.
- Remote sessions: render any host's card, or an aggregated all-hosts roll call, over
  plain SSH with no daemon and no shared storage.
- Ship a thin Claude Code plugin wrapper so CC users get it turnkey.
- Zero hard dependencies beyond POSIX tooling already present (git, sqlite3 on macOS,
  coreutils). `terminal-notifier` stays optional.

**Non-goals (v1)**
- No agent / LLM layer (roadmap).
- No central server, database, or background daemon.
- No Windows support.
- No new metrics beyond what exists today (sparklines/streaks are roadmap).

## Naming & compatibility

- Repo + brand + primary command: **`muster`**.
- `perf` is kept as an alias so existing muscle memory survives.
- Subcommands: `muster [card]` (default), `standup`, `weekly`, `refresh`, `emit`,
  `hosts`, `install`, `uninstall`, `version`. Flags: `--host <name>`, `--all`,
  `--theme <t>`, `--icons <nerd|ascii>`, `--no-color`.

## Architecture

One repo, two faces (shell CLI core + Claude Code plugin wrapper). The renderer, scan
engine, and config are the engine; the plugin and shell hook are thin adapters over it.

```
muster/
├── README.md                 # screenshots, install, themes, config, remote
├── LICENSE                   # MIT
├── install.sh                # detect shell, wire hook, set up XDG dirs, optional remote install
├── uninstall.sh              # remove hook lines + state; never touches user repos
├── bin/
│   └── muster                # CLI dispatcher (subcommands above); `perf` symlink/alias
├── lib/
│   ├── render.sh             # the TUI renderer (from today's lib-render.sh)
│   ├── config.sh             # built-in defaults + loads user override
│   ├── standup.sh            # scan engine (git hygiene, machine health, focus)
│   ├── weekly.sh             # safe disk-reclamation maintenance
│   ├── remote.sh             # NEW: emit/collect host state over SSH
│   └── platform.sh           # NEW: OS detection + capability probes (focus avail?)
├── shell/
│   └── hook.sh               # greeting hook for bash & zsh (instant, bg-refresh)
├── plugin/                   # Claude Code plugin wrapper
│   ├── .claude-plugin/
│   │   └── marketplace.json  # plugin manifest
│   └── skills/
│       └── muster/SKILL.md   # documents the command; SessionStart-style wiring
├── themes/                   # optional extra theme palettes (claude-dark/nord/gruvbox built-in)
├── docs/
│   ├── roadmap.md            # agent layer + future metrics
│   └── superpowers/specs/    # this spec
└── test/
    └── render.bats           # width-math + degradation tests (bats-core or plain sh)
```

### Units and responsibilities

- **`lib/render.sh`** — pure presentation. Input: a key=value state file (or stdin).
  Output: a themed box to stdout. No scanning, no I/O beyond the state file. Already
  built and verified; ported as-is. Honors `MUSTER_THEME/ICONS/MAX_WIDTH`, `NO_COLOR`,
  tty detection.
- **`lib/standup.sh`** — data collection. Scans `REPO_ROOTS`, machine health, and focus;
  writes `state.env` + a markdown note; optionally renders + notifies. Gains a
  `--emit` path that prints state to stdout for remote use.
- **`lib/platform.sh`** — single source of truth for "what can this host measure here?"
  (`focus_available`, `notifier_available`, `disk_cmd`), so degradation lives in one place.
- **`lib/remote.sh`** — fan-out. `collect <host>` = `ssh <host> muster emit`; `--all`
  iterates `MUSTER_HOSTS` in parallel (bounded), tags each result with its host, hands
  them to the renderer for a stacked view.
- **`shell/hook.sh`** — greeting adapter. Renders cached state instantly; refreshes in
  background when stale (>12h). Defines the `muster`/`perf` functions.
- **`plugin/`** — CC adapter. Manifest + a skill that documents the command and wires the
  hook so CC users get the card on session start.

### Paths (XDG, portable)

| Purpose            | Path                                   |
|--------------------|----------------------------------------|
| User config        | `~/.config/muster/config.sh`           |
| Local state        | `~/.local/state/muster/state.env`      |
| Plain fallback line | `~/.local/state/muster/summary.txt`   |
| Standup notes      | `~/.local/state/muster/standup/*.md`   |
| Installed lib/bin  | `~/.local/share/muster/` (or repo dir) |

`install.sh` respects `$XDG_CONFIG_HOME` / `$XDG_STATE_HOME` when set, and seeds
`config.sh` from a documented template on first run.

## Remote sessions (v1) — pull-over-SSH

Design principle: **no daemon, no shared store, no new network surface.** Reuse the
user's existing SSH/Tailscale reachability.

- `muster emit` — prints local `state.env` (regenerating if stale) as key=value to
  stdout. This is the only thing a remote host needs to expose. Read-only, no secrets.
- `muster --host rusty` — runs `ssh rusty muster emit`, renders the returned state as a
  card titled `rusty`. Errors (host down, muster not installed) render a single
  degraded row, never hang the caller.
- `muster --all` — fans out to `MUSTER_HOSTS=(localhost rusty sable …)` from config,
  bounded parallelism, renders a **stacked multi-host view** (one compact box per host,
  or a combined table in narrow terminals). Remote results cached briefly
  (`~/.local/state/muster/remote/<host>.env`, short TTL) so repeated `--all` is fast.
- `muster install --remote rusty` — convenience: scp/clone muster onto a remote host and
  wire its non-interactive path (no shell hook needed remotely; only `emit`).
- **Degradation:** Linux hosts return git/disk/load and `FOCUS_OK=0`; the renderer shows
  `focus  n/a` for them. Hosts without muster yield a clear "not installed" row.

## Data flow

```
                  ┌─────────────┐
  cron/launchd ─► │ standup.sh  │ ─► state.env ─┐
  (8am)           │ (scan)      │   summary.txt │
                  └─────────────┘                ├─► render.sh ─► themed card
  shell start ───────────────────────────────────┘        (greeting / `muster`)

  muster --host h ─► ssh h muster emit ─► (remote state) ─► render.sh ─► host card
  muster --all    ─► fan-out emit over MUSTER_HOSTS ─────► render.sh ─► stacked view
```

## Error handling & degradation

- Renderer never crashes the prompt: corrupt/missing state → plain summary line → silent.
- Non-tty output (LaunchAgent/cron logs, pipes) drops ANSI automatically; `MUSTER_FORCE_COLOR` overrides.
- Bad config is ignored field-by-field with built-in defaults (YAS-style graceful config).
- Remote failures are per-host and isolated; `--all` always renders the hosts that answered.
- `uninstall.sh` only removes muster's own hook lines and state; it never deletes or
  modifies the user's git repos or notes without `--purge`.

## Scheduling

Ship templates, don't hard-wire: a macOS `launchd` plist and a Linux `cron`/systemd-timer
snippet for the daily standup and weekly maintenance, installed opt-in by `install.sh`.
(Today's `~/Library/LaunchAgents/ai.jack.performance.*` plists are the macOS reference.)

## Testing / verification

- **Renderer:** `test/render.bats` feeds hand-written `state.env` fixtures and asserts
  each rendered row's visible width equals the box width across full/medium/narrow tiers,
  in both `nerd` and `ascii` icon modes (strip ANSI, count columns — the method already
  used during the renderer build).
- **Degradation:** fixture with `FOCUS_OK=0` and a corrupt state file → assert clean
  fallback and exit 0.
- **Cross-platform:** run the scan engine on a Linux host (rusty) → assert git/disk/load
  populate and focus is `n/a`, no errors.
- **Remote:** `muster --host localhost` round-trips `emit`→render; `muster --all` with a
  bogus host in the list still renders the good hosts.
- **Install/uninstall:** install into a throwaway `$HOME`, assert hook wired and `muster`
  resolves; uninstall removes hook lines and leaves user repos untouched.
- **Shells:** the renderer and hook pass under bash 3.2 and zsh (the existing constraint).

## Migration from `~/.claude/performance`

1. Move scripts into `muster/lib` + `muster/shell`; rename `last-state.env`→`state.env`,
   `PERF_*`→`MUSTER_*` (keep `PERF_*` read as fallback for one release).
2. `install.sh` relocates config/state to XDG paths and rewrites the `~/.zshrc` hook line
   to point at the installed `shell/hook.sh`.
3. Keep `perf` alias. Old `~/.claude/performance/` can be left in place or removed by the
   user; install is non-destructive.

## Roadmap (post-v1, `docs/roadmap.md`)

- **Agent layer:** a `muster-coach` Claude Code skill/agent that reads `state.env` and
  acts — nudges to commit/push stale repos, drafts the standup's three lines, proposes the
  "one thing" from open loops.
- **Trends:** 7-day focus sparkline + clean-day streak row (the structured state file
  already makes this a non-refactor).
- **Distribution:** Homebrew tap; publish the Claude Code plugin to a marketplace.
- **More signals:** PR/CI status, calendar-aware focus windows.
```
