#!/usr/bin/env bash
# Usage: run-make-target.sh APP_DIR TARGET
# Runs one make target in the toolchain container. The container sees the
# application directory and a cache directory, and nothing else from the runner.
set -euo pipefail
app="$(cd "$1" && pwd)" target="$2"
cache="${RUNNER_TEMP:-/tmp}/make-cache"
mkdir -p "$cache"

in_container() {
  docker run --rm --user "$(id -u):$(id -g)" \
    --cap-drop ALL --security-opt no-new-privileges \
    --volume "$app:/app" --volume "$cache:/cache" --env HOME=/cache \
    toolchain "$@"
}

if [[ ! -f "$app/Makefile" ]]; then
  echo "::error::The repository has no Makefile."
  exit 1
fi

# make treats a missing target as done when a file has the same name, so the
# rule itself is looked up in make's database. With -q, make exits with 1 when
# a target is out of date, which is not an error here.
if ! { in_container make -rRpq 2>/dev/null || true; } |
  awk '/^# Not a target/ {getline; next} {print}' |
  grep "^$target:" > /dev/null; then
  echo "::error::The Makefile has no '$target' target. Required: format-check, lint, test."
  exit 1
fi

# A coverage report that was committed to the repository does not count.
if [[ "$target" == "test" ]]; then rm -rf "${app:?}/coverage.xml"; fi

in_container make "$target"
