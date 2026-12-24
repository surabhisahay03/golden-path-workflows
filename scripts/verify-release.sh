#!/usr/bin/env bash
# Usage: verify-release.sh IMAGE@DIGEST BUILDER_ID [REPOSITORY COMMIT]
# Verifies the signature, SBOM and provenance with the public key in this
# repository. Needs read access to the image, but no Azure access.
set -euo pipefail
image="$1" builder="$2" repository="${3:-}" commit="${4:-}"
[[ "$image" == *@sha256:* ]] || { echo "::error::A digest is required."; exit 1; }
key="$(cd "$(dirname "${BASH_SOURCE[0]}")/../config" && pwd)/cosign.pub"
# The images are signed with a key and have no transparency log entry, so the
# log check is turned off. The signature itself is always checked.
common=(--key "$key" --insecure-ignore-tlog=true)

cosign verify "${common[@]}" "$image" > /dev/null 2>&1 || { echo "::error::The signature is missing or not valid."; exit 1; }
echo "Signature: valid"
cosign verify-attestation "${common[@]}" --type cyclonedx "$image" > /dev/null 2>&1 ||
  { echo "::error::The SBOM attestation is missing or not valid."; exit 1; }
echo "SBOM attestation: valid"
statements="$(cosign verify-attestation "${common[@]}" --type slsaprovenance1 "$image" 2> /dev/null)" ||
  { echo "::error::The provenance attestation is missing or not valid."; exit 1; }
jq -r .payload <<< "$statements" | while read -r payload; do base64 -d <<< "$payload"; echo; done |
  jq -es --arg builder "$builder" --arg source "git+https://github.com/$repository@refs/heads/main" --arg commit "$commit" '
    any(.[].predicate;
      .runDetails.builder.id == $builder and
      ($commit == "" or any(.buildDefinition.resolvedDependencies[];
        .uri == $source and .digest.gitCommit == $commit)))' > /dev/null ||
  { echo "::error::The provenance does not name the expected workflow and commit."; exit 1; }
echo "Provenance: valid, built by $builder"
