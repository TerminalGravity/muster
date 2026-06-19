---
name: muster
description: Use when the user asks to show their dev standup card, machine/focus status, or run muster — renders git hygiene + machine health + focus, locally or across hosts.
---

# muster

`muster` renders a themed dev-standup card (git hygiene, disk/load, focus).

- `muster` — show the cached card
- `muster --all` — roll call across all configured hosts
- `muster refresh` — rescan now
- `muster standup` — full scan + note + notification

Install (once): run `./install.sh` from the muster repo, then open a new terminal.
Configure hosts and themes in `~/.config/muster/config.sh`.
