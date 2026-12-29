#!/usr/bin/env bash
source "$(dirname "$0")/../lib/common.sh"
title "Extra (uv): One ML project: write it on a CPU, train it on a GPU" "https://github.com/astral-sh/uv/issues/12994"

src="$(cd "$(dirname "$0")/../ml-project" && pwd)"
new_volume HOME_VOL
workspace "$HOME_VOL" -v "$src:/src:ro" -- sh -c 'mkdir ml && cp /src/pyproject.toml /src/uv.lock /src/train.py ml/'

before "plain uv sync doesn't pick a PyTorch build"
out=$(workspace "$HOME_VOL" -- sh -c 'cd ml && uv sync --locked -q && .venv/bin/python train.py' 2>&1); tail -1 <<<"$out" | indent
expect "training can't start" grep -q "No module named 'torch'" <<<"$out"

after "CPU workspace: same project, one command"
out=$(workspace "$HOME_VOL" -e WORKSPACE_HARDWARE=cpu -- sh -c 'cd ml && sync-torch --locked -q && .venv/bin/python -W ignore train.py' 2>&1); echo "$out" | indent
expect "the model trains on the CPU" grep -q "+cpu on cpu: y = 3.00x + 2.00" <<<"$out"

after "GPU workspace: same project, same command (dry run, so you don't need a GPU here)"
out=$(workspace "$HOME_VOL" -e WORKSPACE_HARDWARE=gpu -- sh -c 'cd ml && sync-torch --locked --dry-run' 2>&1); grep -E '^hardware| \+ torch==' <<<"$out" | indent
expect "it would install the CUDA build" grep -q ' + torch==.*+cu' <<<"$out"
finish
