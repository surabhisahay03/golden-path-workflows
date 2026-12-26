#!/usr/bin/env bash
# Usage: verify-release.sh IMAGE@DIGEST BUILDER_ID [REPOSITORY COMMIT]
# Verifies the signature, SBOM and provenance with the public key in this
# repository. Needs read access to the image, but no Azure access.
set -euo pipefail
image="$1" builder="$2" repository="${3:-}" commit="${4:-}"
key="$(cd "$(dirname "${BASH_SOURCE[0]}")/../config" && pwd)/cosign.pub"

fail() { echo "::error::$1"; exit 1; }
[[ "$image" == *@sha256:* ]] || fail "A digest is required."

# The images are signed with a key and have no transparency log entry, so the
# log check is turned off. The signature itself is always checked.
options=(--key "$key" --insecure-ignore-tlog=true)

cosign verify "${options[@]}" "$image" > /dev/null 2>&1 ||
  fail "The signature is missing or not valid."
echo "Signature: valid"

cosign verify-attestation "${options[@]}" --type cyclonedx "$image" > /dev/null 2>&1 ||
  fail "The SBOM attestation is missing or not valid."
echo "SBOM attestation: valid"

attestations="$(cosign verify-attestation "${options[@]}" --type slsaprovenance1 "$image" 2> /dev/null)" ||
  fail "The provenance attestation is missing or not valid."

# Each payload is a base64 text that contains one provenance statement. One
# statement must name the expected workflow and, if given, the source commit.
source="git+https://github.com/$repository@refs/heads/main"
jq --exit-status --slurp \
  --arg builder "$builder" --arg source "$source" --arg commit "$commit" '
    def from_expected_commit:
      $commit == "" or any(.buildDefinition.resolvedDependencies[];
        .uri == $source and .digest.gitCommit == $commit);

    map(.payload | @base64d | fromjson | .predicate)
    | any(.[]; .runDetails.builder.id == $builder and from_expected_commit)
  ' <<< "$attestations" > /dev/null ||
  fail "The provenance does not name the expected workflow and commit."
echo "Provenance: valid, built by $builder"
