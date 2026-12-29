#!/usr/bin/env bash
# ./demo.sh          run the three main demos
# ./demo.sh 1 2      run only demos 1 and 2
# ./demo.sh extras   run five more: four about uv, one about ty
# ./demo.sh clean    remove the demo image and any leftover volumes
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source demos/lib/common.sh

if [ "${1:-}" = clean ]; then
  docker volume ls -q --filter label=astral-coder-demo | xargs -r docker volume rm -f
  docker image rm -f "$WS_IMAGE"
  exit 0
fi

scripts=()
if [ $# -eq 0 ]; then scripts=(demos/0*.sh)
elif [ "$1" = extras ]; then scripts=(demos/extras/*.sh)
else
  for n in "$@"; do
    match=(demos/0"$n"-*.sh)
    [ -f "${match[0]}" ] || { echo "No demo $n" >&2; exit 1; }
    scripts+=("${match[0]}")
  done
fi

command -v docker >/dev/null || { echo "Docker is required." >&2; exit 1; }
echo "Building the workspace image (first run takes a minute or two)..."
docker build -q -t "$WS_IMAGE" template/build >/dev/null || exit 1

summary=() status=0
for script in "${scripts[@]}"; do
  start=$SECONDS
  if bash "$script"; then r=PASS; else r=FAIL; status=1; fi
  summary+=("$r  $(basename "$script" .sh)  $((SECONDS - start))s")
done
printf '\n%s\n' "Summary"
printf '  %s\n' "${summary[@]}"
exit $status
