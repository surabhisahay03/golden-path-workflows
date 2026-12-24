#!/usr/bin/env bash
# Proves that the contract rejects bad input. Needs the toolchain image.
set -euo pipefail
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT

# expect_rejected NAME EXPECTED_MESSAGE COMMAND...
expect_rejected() {
  local name="$1" message="$2" output
  shift 2
  if output="$("$@" 2>&1)"; then echo "::error::Accepted: $name"; exit 1; fi
  grep -qF "$message" <<< "$output" || {
    echo "::error::Wrong reason for: $name"
    echo "$output"
    exit 1
  }
  echo "Rejected as expected: $name"
}
coverage() { python3 -I "$scripts/check-coverage.py" "$work/coverage.xml" 80; }

expect_rejected "unknown language" "Unsupported language" \
  "$scripts/validate-language.sh" cobol 1
expect_rejected "path in language" "Unsupported language" \
  "$scripts/validate-language.sh" ../builds/python 3.14
expect_rejected "unknown version" "Unsupported python version" \
  "$scripts/validate-language.sh" python 2.7

expect_rejected "no Makefile" "no Makefile" "$scripts/run-make-target.sh" "$work" lint
printf 'lint:\n\t@false\ntest:\n' > "$work/Makefile"
mkdir "$work/format-check"
expect_rejected "missing target hidden by a directory" "no 'format-check' target" \
  "$scripts/run-make-target.sh" "$work" format-check
expect_rejected "failing target" "Error 1" "$scripts/run-make-target.sh" "$work" lint

echo '<coverage><line hits="1"/></coverage>' > "$work/coverage.xml"
"$scripts/run-make-target.sh" "$work" test
expect_rejected "empty test target with a committed report" "did not produce" coverage
echo '<coverage/>' > "$work/coverage.xml"
expect_rejected "empty report" "no measured lines" coverage
echo '<coverage><line hits="1"/><line hits="0"/></coverage>' > "$work/coverage.xml"
expect_rejected "low coverage" "50.0%" coverage
