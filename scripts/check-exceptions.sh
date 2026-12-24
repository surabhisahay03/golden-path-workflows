#!/usr/bin/env bash
# Every accepted vulnerability needs an ID, a reason and an end date.
set -euo pipefail
file="$(dirname "${BASH_SOURCE[0]}")/../trivy/exceptions.trivyignore.yaml"
yq -o=json '.' "$file" | jq -e '
  (keys == ["vulnerabilities"]) and
  all(.vulnerabilities[];
    (.id // "" | length > 0) and
    (.statement // "" | length > 10) and
    (.expired_at // "" | tostring | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}")))
' > /dev/null || { echo "::error::An exception has no id, statement or expired_at."; exit 1; }
echo "Scan exceptions are valid."
