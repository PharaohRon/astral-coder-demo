#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "7. The right PyTorch for the hardware, with one command" "https://github.com/astral-sh/uv/issues/12994"

src="$(cd "$(dirname "$0")/torch-hw" && pwd)"
new_volume HOME_VOL
workspace "$HOME_VOL" -v "$src:/src:ro" -- sh -c 'mkdir app && cp /src/pyproject.toml /src/uv.lock app/'

before "plain uv sync doesn't pick a build"
out=$(workspace "$HOME_VOL" -- sh -c 'cd app && uv sync --locked --dry-run 2>&1')
echo "$out" | tail -2 | indent
expect "PyTorch wouldn't be installed" test "$(grep -c torch== <<<"$out")" -eq 0

after "same command, same lockfile, two kinds of workspace (dry run)"
for hw in cpu gpu; do
  want='+cpu'; [ $hw = gpu ] && want='+cu'
  out=$(workspace "$HOME_VOL" -e WORKSPACE_HARDWARE=$hw -- sh -c 'cd app && sync-torch --locked --dry-run 2>&1')
  torch=$(grep ' torch==' <<<"$out")
  { grep '^hardware' <<<"$out"; echo "$torch"; } | indent
  expect "$hw workspace gets a torch $want build" grep -qF -- "$want" <<<"$torch"
done

after "real install in a CPU workspace"
out=$(workspace "$HOME_VOL" -e WORKSPACE_HARDWARE=cpu -- sh -c 'cd app && sync-torch --locked -q && .venv/bin/python -W ignore -c "import torch; print(\"torch\", torch.__version__, \"2+2 =\", int(torch.tensor(2) + 2))"' 2>&1)
echo "$out" | indent
expect "PyTorch runs" grep -q "2+2 = 4" <<<"$out"
finish
