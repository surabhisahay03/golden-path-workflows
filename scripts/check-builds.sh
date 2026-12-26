#!/usr/bin/env bash
# Checks the rules that every builds/LANGUAGE/Dockerfile must follow.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../builds"
status=0

problem() {
  echo "::error file=builds/$1::$2"
  status=1
}

for file in */Dockerfile; do
  language="$(dirname "$file")"
  version="$(sed -n '1s/^# golden-path-version: //p' "$file")"
  [[ -n "$version" ]] || problem "$file" "The first line must be '# golden-path-version: VERSION'."
  [[ -f "$file.dockerignore" ]] || problem "$file" "Dockerfile.dockerignore is missing."

  stages="$(sed -nE 's/^FROM .* AS ([a-z]+)$/\1/p' "$file")"
  for stage in toolchain runtime; do
    grep -qx "$stage" <<< "$stages" || problem "$file" "Stage '$stage' is missing."
  done

  # Reads the image name of each FROM line.
  while read -r image; do
    # An earlier stage is not a registry image and needs no digest.
    if grep -qxF "$image" <<< "$stages"; then continue; fi

    [[ "$image" == *@sha256:* ]] || problem "$file" "$image is not pinned by digest."
    if [[ "$image" == "$language":* && "$image" != "$language:$version"-* ]]; then
      problem "$file" "$image does not match version $version."
    fi
  done < <(awk '/^FROM / {print $2}' "$file")
done

[[ "$status" == 0 ]] && echo "Build definitions are valid."
exit "$status"
