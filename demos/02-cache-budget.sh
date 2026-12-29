#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "2. The uv cache stays within a budget" "https://github.com/astral-sh/uv/issues/5731"

new_volume HOME_VOL
before "every new tool version adds to the cache, and prune alone doesn't bring it back down"
out=$(workspace "$HOME_VOL" -- sh -c '
  uv init -q --bare --python 3.13 app && (cd app && uv add -q requests)
  for v in 0.11.0 0.11.10 0.12.0 0.12.5 0.13.0 0.14.0; do
    uvx -q ruff@$v --version >/dev/null; echo "after ruff $v: $(du -sm $UV_CACHE_DIR | cut -f1) MB"
  done
  uv cache prune -q; echo "after prune: $(du -sm $UV_CACHE_DIR | cut -f1) MB"')
echo "$out" | indent
pruned=$(sed -n 's/^after prune: \([0-9]*\) MB/\1/p' <<<"$out")
expect "the cache is still over 100 MB after prune" test "$pruned" -gt 100

after "uv-cache-budget runs every hour (budget here: 100 MB)"
out=$(workspace "$HOME_VOL" -- uv-cache-budget 100)
echo "$out" | indent
expect "the cache is back under budget" test "$(sed -n 's/^after clean: \([0-9]*\) MB/\1/p' <<<"$out")" -le 100
expect "the project's venv still works, offline" workspace "$HOME_VOL" --network none -- app/.venv/bin/python -c "import requests"

after "a runaway cache fills its own workspace disk, not everyone's (disk here: 60 MB)"
new_volume SMALL --opt type=tmpfs --opt device=tmpfs --opt o=size=60m,uid=1000,gid=1000
out=$(docker run --rm -v "$SMALL:/disk" -e UV_CACHE_DIR=/disk/cache "$WS_IMAGE" sh -c 'for v in 0.11.0 0.12.0 0.13.0 0.14.0; do uvx -q ruff@$v --version || exit 1; done' 2>&1)
echo "$out" | tail -5 | indent
expect "uv stops at the workspace's own limit" grep -qi "no space left" <<<"$out"
expect "another workspace is unaffected" workspace "$HOME_VOL" -- uvx -q ruff@0.14.0 --version
finish
