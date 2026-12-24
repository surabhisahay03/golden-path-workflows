#!/usr/bin/env bash
# Checks the rules that every builds/LANGUAGE/Dockerfile must follow.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../builds"
status=0
problem() { echo "::error file=builds/$1::$2"; status=1; }

for file in */Dockerfile; do
  version="$(sed -n '1s/^# golden-path-version: //p' "$file")"
  [[ -n "$version" ]] || problem "$file" "The first line must be '# golden-path-version: VERSION'."
  for stage in toolchain runtime; do
    grep -qE "^FROM .* AS $stage\$" "$file" || problem "$file" "Stage '$stage' is missing."
  done
  # Images from a registry need a digest. Names of earlier stages do not.
  stages="$(sed -nE 's/^FROM .* AS ([a-z]+)$/\1/p' "$file")"
  while read -r image; do
    grep -qx "$image" <<< "$stages" || [[ "$image" == *@sha256:* ]] ||
      problem "$file" "$image is not pinned by digest."
    if [[ "$image" == "${file%/*}":* && "$image" != "${file%/*}:$version"-* ]]; then
      problem "$file" "$image does not match version $version."
    fi
  done < <(awk '/^FROM / {print $2}' "$file")
  [[ -f "$file.dockerignore" ]] || problem "$file" "Dockerfile.dockerignore is missing."
done
[[ "$status" == 0 ]] && echo "Build definitions are valid."
exit "$status"
