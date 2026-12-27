#!/usr/bin/env bash
# Decides whether the calling repository may release, and writes the settings for
# the job to GITHUB_OUTPUT. It reads only values that GitHub sets for the run. An
# application cannot pass or change them.
set -euo pipefail
config="$(cd "$(dirname "${BASH_SOURCE[0]}")/../config" && pwd)/release.json"
: "${GITHUB_REPOSITORY:?}" "${GITHUB_REPOSITORY_ID:?}" "${GITHUB_REF:?}" "${GITHUB_EVENT_NAME:?}" "${GITHUB_SHA:?}"

deny() { echo "::error::Release refused: $1"; exit 1; }

# The ID is permanent. The name is compared as well, so a rename needs a review.
allowed="$(jq -r --arg id "$GITHUB_REPOSITORY_ID" '.allowed_repositories[$id] // ""' "$config")"
[[ -n "$allowed" && "$allowed" == "$GITHUB_REPOSITORY" ]] || deny "this repository is not on the allow-list."
[[ "$GITHUB_REF" == "refs/heads/main" ]] || deny "only the main branch can release."
[[ "$GITHUB_EVENT_NAME" == "push" ]] || deny "only a push to main can release."
[[ "$GITHUB_SHA" =~ ^[0-9a-f]{40}$ ]] || deny "the commit ID is not valid."

image="${GITHUB_REPOSITORY#*/}"
# charts/web-service and validate.yml in golden-path-gitops have the same rule.
[[ "$image" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]] || deny "the repository name is not a valid application name."
registry="$(jq -r .registry "$config")"
{
  echo "registry=$registry"
  echo "candidate=$registry/candidates/$image"
  echo "release=$registry/releases/$image"
  echo "signing-key=$(jq -r .signing_key "$config")"
  echo "build-client-id=$(jq -r .build_client_id "$config")"
  echo "release-client-id=$(jq -r .release_client_id "$config")"
} >> "${GITHUB_OUTPUT:-/dev/stdout}"
echo "Release allowed: $image at $GITHUB_SHA"
