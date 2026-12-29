#!/usr/bin/env bash
source "$(dirname "$0")/../lib/common.sh"
title "Extra (uv): One edited file can't break your other projects" "https://github.com/astral-sh/uv/issues/22979"

make='uv init -q --bare --python 3.13 $p && (cd $p && uv add -q requests)'
edit='f=$(find alpha/.venv -path "*/requests/__init__.py"); echo "raise RuntimeError(\"debug edit left behind\")" >> $f'
try='cd $p && .venv/bin/python -c "import requests; print(\"works\")" 2>&1 | tail -1'
run() { workspace "$1" -e UV_LINK_MODE=hardlink -- sh -c "$2"; }

before "projects alpha and beta share one machine, so they share one cache"
new_volume SHARED
run "$SHARED" "for p in alpha beta; do $make; done; $edit"
out=$(run "$SHARED" "p=beta; $try")
echo "beta (never touched):  $out" | indent
expect "editing alpha's venv broke beta" grep -q "debug edit" <<<"$out"
out=$(run "$SHARED" "p=gamma; $make; $try")
echo "gamma (created after): $out" | indent
expect "new projects get the broken file too" grep -q "debug edit" <<<"$out"

after "one workspace per project, each with its own cache"
new_volume ALPHA
new_volume BETA
run "$ALPHA" "p=alpha; $make; $edit"
out=$(run "$BETA" "p=beta; $make; $try")
echo "beta:  $out" | indent
expect "beta is unaffected" grep -qx works <<<"$out"
# Cleaning only requests is not enough on uv 0.14.0: the edited file stays in files-v0.
out=$(run "$ALPHA" "(cd alpha && uv cache clean -q && uv sync -q --reinstall-package requests); p=alpha; $try")
echo "alpha, after uv cache clean and a reinstall: $out" | indent
expect "alpha can be repaired without touching anything else" grep -qx works <<<"$out"
finish
