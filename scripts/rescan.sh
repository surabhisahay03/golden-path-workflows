#!/usr/bin/env bash
# Usage: rescan.sh ENVIRONMENT_DIR
# Scans the image of every application in an environment of golden-path-gitops,
# such as envs/dev. The directory has one APP/values.yaml for each application.
# Fails when an image is vulnerable, and also when it could not be scanned.
set -euo pipefail
environment="$1"
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

fail() { echo "::error::$1"; exit 1; }

# Known vulnerabilities change every day. An old database would miss new ones.
trivy image --download-db-only
updated="$(trivy version --format json | jq -r '.VulnerabilityDB.UpdatedAt // ""')"
[[ -n "$updated" ]] || fail "The vulnerability database is missing."
age_hours=$((($(date +%s) - $(date --date "$updated" +%s)) / 3600))
((age_hours < 48)) || fail "The vulnerability database is $age_hours hours old."
echo "Vulnerability database: $updated"

shopt -s nullglob
files=("$environment"/*/values.yaml)
((${#files[@]} > 0)) || fail "No values file was found in $environment."

# All images are scanned before the result is reported.
failed=()
for file in "${files[@]}"; do
  app="$(basename "$(dirname "$file")")"
  repository="$(yq '.image.repository // ""' "$file")"
  tag="$(yq '.image.tag // ""' "$file")"
  digest="${tag#*@}"

  if [[ -z "$repository" || ! "$digest" =~ ^sha256:[0-9a-f]{64}$ ]]; then
    echo "::error::$app: the values file has no image digest."
    failed+=("$app")
    continue
  fi

  echo "== $app: $repository@$digest"
  "$scripts/scan.sh" image "$repository@$digest" || failed+=("$app")
done

((${#failed[@]} == 0)) || fail "Vulnerable or not scanned: ${failed[*]}"
echo "Scanned without a blocking result: ${#files[@]} image(s)"
