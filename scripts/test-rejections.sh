#!/usr/bin/env bash
# Proves that the contract rejects bad input. Needs the toolchain image, Trivy
# and crane.
set -euo pipefail
scripts="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT

# expect_rejected NAME EXPECTED_MESSAGE COMMAND...
expect_rejected() {
  local name="$1" message="$2" output
  shift 2
  if output="$("$@" 2>&1)"; then
    echo "::error::Accepted: $name"
    exit 1
  fi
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

# An old public image with critical vulnerabilities that have a fix. It takes the
# same path as a candidate in release.yml.
crane pull alpine:3.14.0@sha256:1775bebec23e1f3ce486989bfc9ff3c4e951690df84aa9f926497d82f2ffca9d "$work/image.tar"
expect_rejected "vulnerable image" "CVE-2021-36159" "$scripts/scan.sh" archive "$work/image.tar"

# authorize REPOSITORY ID REF EVENT
authorize() {
  env GITHUB_OUTPUT=/dev/null GITHUB_SHA=0123456789012345678901234567890123456789 \
    GITHUB_REPOSITORY="$1" GITHUB_REPOSITORY_ID="$2" GITHUB_REF="$3" GITHUB_EVENT_NAME="$4" \
    "$scripts/authorize-release.sh"
}
id="$(jq -r '.allowed_repositories | keys[0]' "$scripts/../config/release.json")"
name="$(jq -r --arg id "$id" '.allowed_repositories[$id]' "$scripts/../config/release.json")"
authorize "$name" "$id" refs/heads/main push
expect_rejected "release from an unknown repository" "not on the allow-list" authorize "$name" 1 refs/heads/main push
expect_rejected "release after a rename" "not on the allow-list" authorize "${name}2" "$id" refs/heads/main push
expect_rejected "release from a branch" "only the main branch" authorize "$name" "$id" refs/heads/feature push
expect_rejected "release from a tag named main" "only the main branch" authorize "$name" "$id" refs/tags/main push
expect_rejected "release by manual start" "only a push" authorize "$name" "$id" refs/heads/main workflow_dispatch
expect_rejected "signing a tag" "digest is required" "$scripts/sign-and-attest.sh" example/app:main key sbom provenance

# The name must fit the rule of golden-path-gitops, even if it is on the list.
# These tests use a copy of the scripts with another list.
config="$scripts/../config/release.json"
mkdir -p "$work/platform/config"
cp -R "$scripts" "$work/platform/scripts"
scripts="$work/platform/scripts"
for name in example/my.app example/my_app example/my--app; do
  jq --arg name "$name" '.allowed_repositories = {"1": $name}' "$config" > "$work/platform/config/release.json"
  expect_rejected "application name ${name#*/}" "not a valid application name" authorize "$name" 1 refs/heads/main push
done
