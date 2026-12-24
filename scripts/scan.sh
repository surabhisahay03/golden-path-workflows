#!/usr/bin/env bash
# Usage: scan.sh create-sbom APP_DIR OUTPUT
#        scan.sh sbom FILE
#        scan.sh image TAG
#
# Reports high and critical vulnerabilities, then fails on critical ones that
# have a fix. Trivy reads its settings from this repository. It also looks for
# settings in the current directory, so this script never runs it inside the
# application directory.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
settings=(--config "$root/trivy/trivy.yaml"
  --ignorefile "$root/trivy/exceptions.trivyignore.yaml")

if [[ "$1" == "create-sbom" ]]; then
  trivy filesystem --config "$root/trivy/trivy.yaml" \
    --format cyclonedx --output "$3" "$2"
  # An SBOM without components means that no lock file was found.
  jq -e '[.components[]? | select(.type == "library")] | length > 0' "$3" > /dev/null || {
    echo "::error::No locked dependencies were found."
    exit 1
  }
  exit
fi

[[ "$1" == "sbom" || "$1" == "image" ]] || { echo "Unknown mode: $1"; exit 2; }

echo "Report: high and critical"
trivy "$1" "${settings[@]}" --scanners vuln --severity HIGH,CRITICAL --exit-code 0 "$2"
echo "Gate: critical with a fix available"
trivy "$1" "${settings[@]}" --scanners vuln --severity CRITICAL --ignore-unfixed \
  --skip-db-update --exit-code 1 "$2"
