#!/usr/bin/env bash
# ./demo.sh          run all seven demos
# ./demo.sh 1 5      run only demos 1 and 5
# ./demo.sh clean    remove the demo image and any leftover volumes
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
source demos/lib/common.sh

if [ "${1:-}" = clean ]; then
  docker volume ls -q --filter label=astral-coder-demo | xargs -r docker volume rm -f
  docker image rm -f "$WS_IMAGE"
  exit 0
fi

command -v docker >/dev/null || { echo "Docker is required." >&2; exit 1; }
echo "Building the workspace image (first run takes a minute or two)..."
docker build -q -t "$WS_IMAGE" template/build >/dev/null || exit 1

[ $# -gt 0 ] || set -- 1 2 3 4 5 6 7
summary=() status=0
for n in "$@"; do
  script=(demos/0"$n"-*.sh)
  [ -f "${script[0]}" ] || { echo "No demo $n" >&2; exit 1; }
  start=$SECONDS
  if bash "${script[0]}"; then r=PASS; else r=FAIL; status=1; fi
  summary+=("$r  $(basename "${script[0]}" .sh)  $((SECONDS - start))s")
done
printf '\n%s\n' "Summary"
printf '  %s\n' "${summary[@]}"
exit $status
