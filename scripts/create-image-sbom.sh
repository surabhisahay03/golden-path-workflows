#!/usr/bin/env bash
# Usage: create-image-sbom.sh ARCHIVE IMAGE@DIGEST OUTPUT
# Creates a CycloneDX SBOM from a saved image. Trivy knows only the file name, so
# the image name is set afterwards.
set -euo pipefail
archive="$1" image="$2" output="$3"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

trivy image --config "$root/trivy/trivy.yaml" --format cyclonedx --input "$archive" |
  jq --arg image "$image" '.metadata.component.name = $image' > "$output"
