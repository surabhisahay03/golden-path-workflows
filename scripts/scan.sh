#!/usr/bin/env bash
# Usage: scan.sh image TAG
#        scan.sh archive FILE    (an image that was saved as a file)
#        scan.sh sbom FILE
#
# Reports high and critical vulnerabilities, then fails on critical ones that
# have a fix. Trivy reads its settings from this repository. It also looks for
# settings in the current directory, so this script must not be started inside
# the application directory.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

case "$1" in
  image) target=(image "$2") ;;
  archive) target=(image --input "$2") ;;
  sbom) target=(sbom "$2") ;;
  *) echo "Unknown mode: $1"; exit 2 ;;
esac
settings=(--config "$root/trivy/trivy.yaml"
  --ignorefile "$root/trivy/exceptions.trivyignore.yaml"
  --scanners vuln)

echo "Report: high and critical"
trivy "${target[@]}" "${settings[@]}" --severity HIGH,CRITICAL --exit-code 0

echo "Gate: critical with a fix available"
trivy "${target[@]}" "${settings[@]}" --severity CRITICAL --ignore-unfixed \
  --skip-db-update --exit-code 1
