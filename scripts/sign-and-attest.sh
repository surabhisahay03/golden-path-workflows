#!/usr/bin/env bash
# Usage: sign-and-attest.sh IMAGE@DIGEST KEY SBOM PROVENANCE
# Signs the digest and attaches the SBOM and provenance as signed attestations.
# The signing configuration names no transparency log, so nothing is published.
set -euo pipefail
image="$1" key="$2" sbom="$3" provenance="$4"
[[ "$image" == *@sha256:* ]] || { echo "::error::A digest is required."; exit 1; }
config="$(cd "$(dirname "${BASH_SOURCE[0]}")/../config" && pwd)/signing-config.json"
common=(--yes --key "$key" --signing-config "$config")
cosign sign "${common[@]}" "$image"
cosign attest "${common[@]}" --type cyclonedx --predicate "$sbom" "$image"
cosign attest "${common[@]}" --type slsaprovenance1 --predicate "$provenance" "$image"
