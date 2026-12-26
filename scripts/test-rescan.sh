#!/usr/bin/env bash
# Proves that the rescan fails for a vulnerable image, and whenever it could not
# scan. Needs Trivy.
set -euo pipefail
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT

# write_values TEST REPOSITORY TAG
write_values() {
  mkdir -p "$work/$1/app"
  printf 'image:\n  repository: %s\n  tag: %s\n' "$2" "$3" > "$work/$1/app/values.yaml"
}

# expect_failure TEST EXPECTED_MESSAGE
expect_failure() {
  local output
  if output="$("$scripts/rescan.sh" "$work/$1" 2>&1)"; then
    echo "::error::Passed: $1"
    exit 1
  fi
  if ! grep --quiet --fixed-strings "$2" <<< "$output"; then
    echo "::error::Wrong reason for: $1"
    echo "$output"
    exit 1
  fi
  echo "Failed as expected: $1"
}

# An old public image with critical vulnerabilities that have a fix.
write_values vulnerable-image docker.io/library/alpine \
  3.14.0@sha256:1775bebec23e1f3ce486989bfc9ff3c4e951690df84aa9f926497d82f2ffca9d
expect_failure vulnerable-image "CVE-2021-36159"

write_values missing-digest docker.io/library/alpine 3.14.0
expect_failure missing-digest "the values file has no image digest"

write_values unreadable-image localhost:1/releases/app \
  "main@sha256:0000000000000000000000000000000000000000000000000000000000000000"
expect_failure unreadable-image "Vulnerable or not scanned: app"

mkdir "$work/no-applications"
expect_failure no-applications "No values file was found"

# A stand-in for Trivy that reports an old database.
mkdir "$work/bin"
cat > "$work/bin/trivy" << 'SCRIPT'
#!/usr/bin/env bash
[[ "$1" != "version" ]] || echo '{"VulnerabilityDB": {"UpdatedAt": "2026-01-01T00:00:00Z"}}'
SCRIPT
chmod +x "$work/bin/trivy"
export PATH="$work/bin:$PATH"
mkdir "$work/old-database"
expect_failure old-database "The vulnerability database is"
