#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
tag=0.31.0 repo=https://github.com/fastapi/typer.git
title "3. Start on a real project, and pick it up again tomorrow" "Uses: uv, Ruff and ty. Issue: https://github.com/astral-sh/uv/issues/8737"
echo "    Project: Typer $tag. Its maintainers run Ruff and ty through uv before each commit"

# The folders Typer checks, from its scripts/lint.sh
checks='uv run --locked ruff check typer tests docs_src scripts && uv run --locked ruff format --check typer tests docs_src scripts && uv run --locked ty check typer'

before "a plain uv container with only the code saved"
new_volume CODE
docker run --rm --user root -v "$CODE:/workspaces" -w /workspaces "$WS_IMAGE" git -c advice.detachedHead=false clone -q --depth 1 -b "$tag" "$repo" 2>/dev/null
stock() { docker run --rm -v "$CODE:/workspaces" -w /workspaces/typer "${@:2}" "$STOCK_IMAGE" sh -c "$1" 2>&1; }
out=$(stock "$checks"); tail -1 <<<"$out" | sed 's/^/day 1: /' | indent
out=$(stock "$checks"); grep -E 'Ignoring|Downloading cpython|Creating|checks passed' <<<"$out" | sed 's/^/day 2: /' | indent
expect "day 2 starts with downloading Python and rebuilding the venv" grep -q "Creating virtual environment" <<<"$out"
out=$(stock "$checks" --network none -e UV_HTTP_RETRIES=0); echo "day 3, no network: $(grep -m1 -i error <<<"$out")" | indent
expect "without a network, uv run fails, so neither check runs" test "$(grep -c 'checks passed' <<<"$out")" -eq 0

after "the workspace clones the repo and uv installs everything when it starts"
new_volume HOME_VOL
out=$(workspace "$HOME_VOL" -e PROJECT_REPO_URL="$repo" -e PROJECT_REPO_REF="$tag" -- sh -c "start-project && cd typer && $checks" 2>&1)
echo "$out" | sed 's/^/day 1: /' | indent
expect "Ruff and ty pass on day 1" test "$(grep -c 'All checks passed' <<<"$out")" -eq 2
out=$(workspace "$HOME_VOL" --network none -- sh -c "cd typer && $checks" 2>&1); echo "$out" | sed 's/^/day 2, no network: /' | indent
expect "Ruff and ty work right away on day 2, even without a network" test "$(grep -c 'All checks passed' <<<"$out")" -eq 2
expect "nothing was rebuilt" test "$(grep -ci creating <<<"$out")" -eq 0
echo "    running Typer's full test suite, about 30 seconds..."
out=$(workspace "$HOME_VOL" --network none -e TERMINAL_WIDTH=3000 -e _TYPER_FORCE_DISABLE_TERMINAL=1 -- sh -c 'cd typer && uv run --locked pytest -q -p no:sugar -n 4' 2>&1)
echo "day 2, no network: $(tail -1 <<<"$out")" | indent
expect "so do all of Typer's tests" grep -Eq "^[0-9]+ passed" <<<"$(tail -1 <<<"$out")"
finish
