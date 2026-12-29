#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "1. Start work on a real project, and pick it up again tomorrow" "https://github.com/astral-sh/uv/issues/8737"
echo "    Project: Flask $FLASK_TAG, with its own test suite"

before "a plain uv container with only the code saved"
new_volume CODE
clone_flask "$CODE" /workspaces --user root
stock() { docker run --rm -v "$CODE:/workspaces" -w /workspaces/flask -e UV_PYTHON=3.13 "${@:2}" "$STOCK_IMAGE" sh -c "$1" 2>&1; }
out=$(stock 'uv run --locked pytest -q | tail -1'); echo "day 1: $(tail -1 <<<"$out")" | indent
out=$(stock 'uv run --locked pytest -q'); grep -E 'Ignoring|Downloading cpython|Creating|passed' <<<"$out" | sed 's/^/day 2: /' | indent
expect "day 2 starts with downloading Python and rebuilding the venv" grep -q "Creating virtual environment" <<<"$out"
out=$(stock 'uv run --locked pytest -q' --network none -e UV_HTTP_RETRIES=0); echo "day 3, no network: $(grep -m1 -i error <<<"$out")" | indent
expect "without a network, you can't run the tests at all" test "$(grep -c passed <<<"$out")" -eq 0

after "the workspace clones the repo and installs everything when it starts"
new_volume HOME_VOL
out=$(workspace "$HOME_VOL" -e PROJECT_REPO_URL=https://github.com/pallets/flask.git -e PROJECT_REPO_REF="$FLASK_TAG" -- sh -c 'start-project && cd flask && uv run --locked pytest -q | tail -1' 2>&1)
echo "$out" | sed 's/^/day 1: /' | indent
expect "all tests pass on day 1" grep -q "490 passed" <<<"$out"
out=$(workspace "$HOME_VOL" --network none -- sh -c 'cd flask && uv run --offline --locked pytest -q' 2>&1)
echo "day 2, no network: $(tail -1 <<<"$out")" | indent
expect "day 2 works right away, even without a network" grep -q "490 passed" <<<"$out"
expect "nothing was rebuilt" test "$(grep -ci creating <<<"$out")" -eq 0
finish
