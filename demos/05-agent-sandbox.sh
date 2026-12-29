#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "5. uv works inside the Codex sandbox" "https://github.com/astral-sh/uv/issues/16820"

# Uses the real `codex sandbox` command. No login or API key needed.
new_volume HOME_VOL
run() { workspace "$HOME_VOL" --security-opt seccomp=unconfined -- sh -c "$1" 2>&1; }
run 'uv init -q --bare --python 3.13 app && cd app && uv add -q requests'
print='uv run python -c "import requests; print(\"requests works in the sandbox\")"'
blocked="read-only file system\|permission denied"

before "Codex's built-in :workspace permissions"
out=$(run "cd app && codex sandbox -P :workspace -- $print")
echo "$out" | indent
expect "uv can't write to its cache" grep -qi "$blocked" <<<"$out"

after "the template's default permissions add uv's cache"
out=$(run "cd app && codex sandbox -- $print")
echo "$out" | indent
expect "uv works" grep -q "works in the sandbox" <<<"$out"
out=$(run 'cd app && codex sandbox -- touch /home/coder/escaped')
echo "$out" | indent
expect "the sandbox is still on: writing elsewhere in home is blocked" grep -qi "$blocked" <<<"$out"
finish
