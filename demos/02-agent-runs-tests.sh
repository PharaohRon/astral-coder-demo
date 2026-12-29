#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "2. Let a coding agent run your tests, with its sandbox on" "https://github.com/astral-sh/uv/issues/16820"
echo "    Project: Flask $FLASK_TAG. Uses the real codex sandbox command, no login needed"

new_volume HOME_VOL
clone_flask "$HOME_VOL" /home/coder -w /home/coder/projects
run() { workspace "$HOME_VOL" --security-opt seccomp=unconfined -- sh -c "cd flask && $1" 2>&1; }
run 'uv sync -q --locked'
blocked="read-only file system\|permission denied"

before "Codex's built-in :workspace permissions"
out=$(run 'codex sandbox -P :workspace -- uv run --locked pytest -q'); tail -3 <<<"$out" | indent
expect "the agent can't run the tests" grep -qi "$blocked" <<<"$out"

after "the template's permissions, which add uv's cache"
out=$(run 'codex sandbox -- uv run --locked pytest -q'); tail -1 <<<"$out" | indent
expect "the agent can run the tests" grep -q "490 passed" <<<"$out"
out=$(run 'codex sandbox -- touch /home/coder/escaped'); echo "$out" | indent
expect "it still can't write elsewhere in your home folder" grep -qi "$blocked" <<<"$out"
out=$(run 'codex sandbox -- curl -sS -m 5 https://example.com'); echo "$out" | indent
expect "it still can't reach the network" grep -qi "could not resolve\|failed to connect\|couldn't connect" <<<"$out"
finish
