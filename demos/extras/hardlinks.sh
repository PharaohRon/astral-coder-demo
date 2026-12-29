#!/usr/bin/env bash
source "$(dirname "$0")/../lib/common.sh"
title "Extra (uv): Hardlinks work, so installs don't use double the disk" "https://github.com/astral-sh/uv/issues/17962"

show='f=$(find .venv -path "*/numpy/version.py"); echo "links=$(stat -c %h "$f")"; echo "disk used by cache + venv: $(du -smc "$UV_CACHE_DIR" .venv | tail -1 | cut -f1) MB"'

before "cache and project are on the same disk but in two separate mounts"
new_volume DISK
docker run --rm -v "$DISK:/disk" "$STOCK_IMAGE" mkdir -p /disk/cache /disk/workspaces
out=$(docker run --rm -w /workspaces \
  --mount type=volume,src="$DISK",dst=/cache,volume-subpath=cache \
  --mount type=volume,src="$DISK",dst=/workspaces,volume-subpath=workspaces \
  -e UV_CACHE_DIR=/cache -e UV_LINK_MODE=hardlink "$STOCK_IMAGE" \
  sh -c "uv init -q --bare --python 3.13 . && uv add numpy 2>&1 | grep -i -A1 warning; $show")
echo "$out" | indent
expect "uv can't hardlink across the two mounts" grep -qi "failed to hardlink" <<<"$out"
expect "files were copied" grep -q "links=1" <<<"$out"

after "cache and project are on one mount"
new_volume HOME_VOL
out=$(workspace "$HOME_VOL" -e UV_LINK_MODE=hardlink -- sh -c "mkdir app && cd app && uv init -q --bare --python 3.13 . && uv add numpy 2>&1 | grep -i -A1 warning; $show")
echo "$out" | indent
expect "no warning" test "$(grep -ci warning <<<"$out")" -eq 0
expect "cache and venv share the same file" grep -q "links=2" <<<"$out"
finish
