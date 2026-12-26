#!/usr/bin/env bash
# Usage: fetch-candidate.sh REPOSITORY TAG OUTPUT
# Saves the candidate as a file for the scan and writes its digest to
# GITHUB_OUTPUT. The tag is read once. Everything after that uses the digest, so
# a candidate that is replaced during the release has no effect.
set -euo pipefail
repository="$1" tag="$2" output="$3"

fail() { echo "::error::$1"; exit 1; }

digest="$(crane digest "$repository:$tag")"
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || fail "The candidate has no valid digest."

# An index can hold images for several platforms. "crane pull" would save only
# one of them for the scan, but the release would copy all of them.
crane manifest "$repository@$digest" | jq --exit-status '
  (.mediaType == "application/vnd.docker.distribution.manifest.v2+json" or
   .mediaType == "application/vnd.oci.image.manifest.v1+json")
  and (has("manifests") | not)' > /dev/null ||
  fail "Release refused: the candidate must be a single image, not a multi-platform index."

crane pull "$repository@$digest" "$output"
echo "digest=$digest" >> "${GITHUB_OUTPUT:-/dev/stdout}"
echo "Fetched: $repository@$digest"
