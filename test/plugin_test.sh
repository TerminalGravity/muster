#!/bin/bash
# Test Claude Code plugin wrapper — valid manifest + documented skill.
DIR=$(cd "$(dirname "$0")" && pwd); . "$DIR/lib.sh"
man="$DIR/../plugin/.claude-plugin/marketplace.json"
# valid JSON (use python3 if present, else node)
if command -v python3 >/dev/null 2>&1; then python3 -c "import json,sys; json.load(open('$man'))" 2>/dev/null; rc=$?
else node -e "require('$man')" 2>/dev/null; rc=$?; fi
assert_eq "0" "$rc" "marketplace.json is valid JSON"
skill="$DIR/../plugin/skills/muster/SKILL.md"
assert_contains "name:" "$(head -5 "$skill")" "SKILL.md has frontmatter name"
assert_contains "muster" "$(cat "$skill")" "SKILL.md documents the muster command"
finish
