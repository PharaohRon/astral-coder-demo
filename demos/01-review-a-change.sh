#!/usr/bin/env bash
source "$(dirname "$0")/lib/common.sh"
title "1. Check a teammate's change before it ships" "Uses: uv, Ruff and ty"
echo "    Project: demos/shop-api, a small order service. The change adds discount codes"

new_volume HOME_VOL
shop() { workspace "$HOME_VOL" -v "$DEMOS:/demos:ro" -- sh -c "cd shop-api && $1" 2>&1; }
workspace "$HOME_VOL" -v "$DEMOS:/demos:ro" -- cp -r /demos/shop-api .

step "uv" "installs Python and every package, including Ruff and ty, from uv.lock"
out=$(shop 'uv sync --locked'); grep -E '^(Prepared|Installed)| \+ (flask|pytest|ruff|ty)==' <<<"$out" | indent
expect "uv installed the locked Ruff and ty" test "$(grep -cE ' \+ (ruff|ty)==' <<<"$out")" -eq 2

before "you only run the tests"
out=$(shop 'uv run --locked pytest -q'); tail -1 <<<"$out" | indent
expect "every test passes, so it looks ready to ship" grep -q "4 passed" <<<"$out"
out=$(shop 'uv run --locked python /demos/lib/shop_customers.py'); echo "$out" | indent
expect "but Ben's receipt includes Ana's mug" grep -q "^Ben.*mug" <<<"$out"
expect "and a mistyped code crashes the service" grep -q "^Cy.*crashed" <<<"$out"

after "you run Ruff and ty as well"
step "Ruff" "formats the code, fixes what it safely can, and reports the rest"
out=$(shop 'uv run --locked ruff check --fix --output-format concise; uv run --locked ruff format'); echo "$out" | indent
expect "Ruff found the receipt bug (rule B006)" grep -q "orders.py.*B006" <<<"$out"
step "ty" "checks that values are what the code expects"
out=$(shop 'uv run --locked ty check'); echo "$out" | indent
expect "ty found the crash: the discount can be None" grep -q "percent.*None" <<<"$out"

step "You" "fix both bugs and add a test for each (demos/lib/shop-fix.patch)"
shop 'git apply /demos/lib/shop-fix.patch' | indent
out=$(shop check-project); echo "$out" | indent
expect "Ruff, ty and all 6 tests pass" grep -q "All checks passed$" <<<"$(tail -1 <<<"$out")"
out=$(shop 'uv run --locked python /demos/lib/shop_customers.py'); echo "$out" | indent
expect "Ben only sees his own hat" test "$(grep -c '^Ben.*mug' <<<"$out")" -eq 0
expect "a mistyped code gets a clear error" grep -q "^Cy.*400" <<<"$out"
finish
