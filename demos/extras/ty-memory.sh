#!/usr/bin/env bash
source "$(dirname "$0")/../lib/common.sh"
title "Extra (ty): ty on a repo with gigabytes of notebooks" "https://github.com/astral-sh/ty/issues/4571"

here="$(cd "$(dirname "$0")" && pwd)"
skip=(-v "$here/skip-notebooks.toml:/home/coder/.config/ty/ty.toml:ro")
new_volume HOME_VOL
run() { # run MEMORY SCRIPT [docker options]
  local mem=$1 script=$2; shift 2
  workspace "$HOME_VOL" --memory "$mem" --memory-swap "$mem" -v "$here/../lib:/demo-lib:ro" "$@" -- sh -c "$script" 2>&1
}
check='cd big-repo && ty check; echo "exit=$?"'
server='uv run -q --no-project python /demo-lib/ty_server_memory.py big-repo services/api/main.py'

run 2g 'uv run -q --no-project python /demo-lib/make_notebook_repo.py big-repo
  echo "generated repo: $(find big-repo -name "*.py" | wc -l) Python file, $(find big-repo -name "*.ipynb" | wc -l) notebooks, $(du -sm big-repo | cut -f1) MB"' | indent

before "default ty settings, 1 GB of memory"
out=$(run 1g "$check"); echo "$out" | indent
expect "ty check is killed for using too much memory (exit 137)" grep -q "exit=137" <<<"$out"

after "skip notebooks, still 1 GB"
out=$(run 1g "$check" "${skip[@]}"); echo "$out" | indent
expect "ty check passes" grep -q "exit=0" <<<"$out"

after "or keep the notebooks and give the workspace 4 GB"
out=$(run 4g "$check"); echo "$out" | indent
expect "ty check passes with notebooks included" grep -q "exit=0" <<<"$out"

after "language server: open one small file, then search for a symbol"
out="default settings: $(run 4g "$server")
skip notebooks:   $(run 4g "$server" "${skip[@]}")"
echo "$out" | indent
big=$(sed -n 's/^default.*peak \([0-9]*\) MB.*/\1/p' <<<"$out")
small=$(sed -n 's/^skip.*peak \([0-9]*\) MB.*/\1/p' <<<"$out")
expect "the server uses at least 10x less memory" test "${big:-0}" -ge "$(( ${small:-999999} * 10 ))"
finish
