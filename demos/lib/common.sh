# Shared helpers. Every demo shows BEFORE (stock setup) and AFTER (workspace setup)
# and exits non-zero if either one doesn't behave as described.
WS_IMAGE="${WS_IMAGE:-astral-coder-demo:local}"
STOCK_IMAGE="${STOCK_IMAGE:-ghcr.io/astral-sh/uv:0.14.0-trixie-slim}"
RUN_ID="acd-$$"
VOLUMES=()
FAILED=0

if [ -t 1 ]; then B=$'\e[1m' G=$'\e[32m' R=$'\e[31m' Y=$'\e[33m' N=$'\e[0m'; else B='' G='' R='' Y='' N=''; fi

title()  { printf '\n%s\n%s\n' "${B}=== $1${N}" "    $2"; }
before() { printf '\n%s\n' "${Y}BEFORE: $1${N}"; }
after()  { printf '\n%s\n' "${G}AFTER: $1${N}"; }
expect() { # expect "description" command...
  local d=$1; shift
  if "$@" >/dev/null 2>&1; then echo "  ${G}ok${N}    $d"; else echo "  ${R}FAIL${N}  $d"; FAILED=1; fi
}
indent() { sed 's/^/    /'; }

new_volume() { # new_volume VAR [docker volume create options]
  local __var=$1 name; shift
  name="$RUN_ID-${__var,,}"
  docker volume create --label astral-coder-demo "$@" "$name" >/dev/null
  VOLUMES+=("$name")
  printf -v "$__var" '%s' "$name"
}

# workspace VOLUME [docker options] -- command...
# A container started the way the Coder template starts one.
workspace() {
  local vol=$1 opts=(); shift
  while [ "$1" != -- ]; do opts+=("$1"); shift; done; shift
  docker run --rm -v "$vol:/home/coder" -w /home/coder/projects "${opts[@]}" "$WS_IMAGE" "$@"
}

cleanup() { [ ${#VOLUMES[@]} -eq 0 ] || docker volume rm -f "${VOLUMES[@]}" >/dev/null 2>&1; }
trap cleanup EXIT
finish() { exit "$FAILED"; }

# A real project with a real test suite. Flask uses uv and has 490 tests.
FLASK_TAG=3.1.3
clone_flask() { # clone_flask VOLUME MOUNT_POINT
  docker run --rm -v "$1:$2" -w "$2" "${@:3}" "$WS_IMAGE" \
    git -c advice.detachedHead=false clone -q --depth 1 -b "$FLASK_TAG" https://github.com/pallets/flask.git 2>/dev/null
}
