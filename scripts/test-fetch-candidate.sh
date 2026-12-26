#!/usr/bin/env bash
# Proves that a release accepts a single image and refuses a multi-platform
# index. Uses a registry on this machine. Needs crane.
set -euo pipefail
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repository="localhost:5005/candidates/test"
work="$(mktemp -d)"
trap 'kill "$registry_pid" 2> /dev/null || true; rm -rf "${work:?}"' EXIT

crane registry serve --address localhost:5005 > "$work/registry.log" 2>&1 &
registry_pid=$!
curl --silent --fail --retry 10 --retry-connrefused --retry-delay 1 http://localhost:5005/v2/ > /dev/null

for platform in amd64 arm64; do
  echo "$platform" > "$work/platform"
  tar --create --file "$work/layer.tar" --directory "$work" platform
  crane append --oci-empty-base --new_layer "$work/layer.tar" --new_tag "$repository:$platform" 2> /dev/null
done
crane index append --manifest "$repository:amd64" --manifest "$repository:arm64" --tag "$repository:index" 2> /dev/null

"$scripts/fetch-candidate.sh" "$repository" amd64 "$work/image.tar"
[[ -s "$work/image.tar" ]] || { echo "::error::The single image was not saved."; exit 1; }
echo "Accepted as expected: single image"

if output="$("$scripts/fetch-candidate.sh" "$repository" index "$work/index.tar" 2>&1)"; then
  echo "::error::Accepted: multi-platform index"
  exit 1
fi
grep --quiet "must be a single image" <<< "$output" || {
  echo "::error::Wrong reason for: multi-platform index"
  echo "$output"
  exit 1
}
[[ ! -e "$work/index.tar" ]] || { echo "::error::The index was saved."; exit 1; }
echo "Rejected as expected: multi-platform index"
