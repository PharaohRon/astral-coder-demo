#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "2. Let a coding agent check its own work, with its sandbox on" "Uses: uv, Ruff and ty. Issue: https://github.com/astral-sh/uv/issues/16820"
echo "    Same project as demo 1. Its AGENTS.md tells agents to run check-project"
echo "    This runs the real codex sandbox command, but no AI model. A saved patch stands in for the agent's edit"

new_volume HOME_VOL
run() { workspace "$HOME_VOL" --security-opt seccomp=unconfined -v "$DEMOS:/demos:ro" -- sh -c "cd shop-api && $1" 2>&1; }
workspace "$HOME_VOL" -v "$DEMOS:/demos:ro" -- cp -r /demos/shop-api .
run 'uv sync -q --locked'
blocked="read-only file system\|permission denied"

before "Codex's built-in :workspace permissions"
out=$(run 'codex sandbox -P :workspace -- uv run --locked ruff check'); echo "$out" | indent
expect "uv run fails, and that's how the project runs Ruff, ty and its tests" grep -qi "$blocked" <<<"$out"

after "the template's permissions, which add uv's cache"
out=$(run 'codex sandbox -- check-project --fix'); echo "$out" | indent
expect "Ruff tells the agent about the receipt bug" grep -q "B006" <<<"$out"
expect "ty tells it about the crash" grep -q "percent.*None" <<<"$out"
echo "    ...the agent edits the code..."
out=$(run 'codex sandbox -- git apply /demos/lib/shop-fix.patch && codex sandbox -- check-project'); echo "$out" | indent
expect "Ruff, ty and the tests all pass" grep -q "All checks passed$" <<<"$(tail -1 <<<"$out")"

out=$(run 'codex sandbox -- touch /home/coder/escaped'); echo "$out" | indent
expect "it still can't write elsewhere in your home folder" grep -qi "$blocked" <<<"$out"
out=$(run 'codex sandbox -- curl -sS -m 5 https://example.com'); echo "$out" | indent
expect "it still can't reach the network" grep -qi "could not resolve\|failed to connect\|couldn't connect" <<<"$out"
finish
