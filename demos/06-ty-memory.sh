#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "6. ty doesn't run out of memory on a notebook-heavy repo" "https://github.com/astral-sh/ty/issues/4571"

lib="$(cd "$(dirname "$0")/lib" && pwd)"
new_volume HOME_VOL
run() { # run MEMORY SCRIPT
  workspace "$HOME_VOL" --memory "$1" --memory-swap "$1" -v "$lib:/demo-lib:ro" -- sh -c "$2" 2>&1
}
off='mv ~/.config/ty/ty.toml ~/.config/ty/off.toml'
on='mv ~/.config/ty/off.toml ~/.config/ty/ty.toml'
check='(cd big-repo && ty check; echo "exit=$?")'
server='uv run -q --no-project python /demo-lib/ty_server_memory.py big-repo services/api/main.py'

run 2g 'uv run -q --no-project python /demo-lib/make_notebook_repo.py big-repo
  echo "sample repo: $(find big-repo -name "*.py" | wc -l) Python file, $(find big-repo -name "*.ipynb" | wc -l) notebooks, $(du -sm big-repo | cut -f1) MB"' | indent

before "default ty settings, 1 GB of memory"
out=$(run 1g "$off; $check; $on")
echo "$out" | indent
expect "ty check is killed for using too much memory (exit 137)" grep -q "exit=137" <<<"$out"

after "the template's ty config skips notebooks, still 1 GB"
out=$(run 1g "$check")
echo "$out" | indent
expect "ty check passes" grep -q "exit=0" <<<"$out"

after "or keep the notebooks and give the workspace 4 GB"
out=$(run 4g "$off; $check; $on")
echo "$out" | indent
expect "ty check passes with notebooks included" grep -q "exit=0" <<<"$out"

after "language server: open one small file, then search for a symbol"
out=$(run 4g "$off; echo \"default settings:  \$($server)\"; $on; echo \"template settings: \$($server)\"")
echo "$out" | indent
big=$(sed -n 's/^default.*peak \([0-9]*\) MB.*/\1/p' <<<"$out")
small=$(sed -n 's/^template.*peak \([0-9]*\) MB.*/\1/p' <<<"$out")
expect "the server uses at least 10x less memory" test "${big:-0}" -ge "$(( ${small:-999999} * 10 ))"
finish
