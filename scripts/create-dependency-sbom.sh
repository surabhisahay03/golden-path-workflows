#!/usr/bin/env bash
# Usage: create-dependency-sbom.sh APP_DIR OUTPUT
# Creates a CycloneDX SBOM from the lock file of an application. Trivy also looks
# for settings in the current directory, so this script must not be started inside
# the application directory.
set -euo pipefail
app="$1" output="$2"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

trivy filesystem --config "$root/trivy/trivy.yaml" --format cyclonedx --output "$output" "$app"

libraries="$(jq '[.components[]? | select(.type == "library")] | length' "$output")"
if [[ "$libraries" == 0 ]]; then
  echo "::error::No locked dependencies were found."
  exit 1
fi
