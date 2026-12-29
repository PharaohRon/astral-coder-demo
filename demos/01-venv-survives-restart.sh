#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "1. The venv survives a restart" "https://github.com/astral-sh/uv/issues/8737"

before "only the project folder is on a volume, like a typical dev container"
new_volume CODE
stock() { docker run --rm -v "$CODE:/workspaces" -w /workspaces/app -e UV_PYTHON=3.13 "$STOCK_IMAGE" sh -c "$1"; }
stock 'uv init -q --bare --python 3.13 . && uv add -q requests && echo "venv created, python -> $(readlink .venv/bin/python)"' | indent
echo "    ...container replaced..."
out=$(stock 'test -e .venv/bin/python && echo link-ok || echo link-broken; uv run python -c "import requests" 2>&1')
echo "$out" | indent
expect "the venv's python link is broken after the restart" grep -q link-broken <<<"$out"
expect "uv has to rebuild the venv" grep -qi "creating virtual environment" <<<"$out"

after "cache, Python and project share one persistent home volume"
new_volume HOME_VOL
workspace "$HOME_VOL" -- sh -c 'uv init -q --bare --python 3.13 app && cd app && uv add -q requests && echo "venv created, python -> $(readlink .venv/bin/python)"' | indent
echo "    ...container replaced, network off..."
out=$(workspace "$HOME_VOL" --network none -- sh -c 'cd app && uv run --offline python -c "import requests; print(\"requests\", requests.__version__, \"works\")" 2>&1')
echo "$out" | indent
expect "same venv works right away, even offline" grep -q works <<<"$out"
expect "nothing was rebuilt" test "$(grep -ci creating <<<"$out")" -eq 0
finish
