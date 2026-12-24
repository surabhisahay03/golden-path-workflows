#!/usr/bin/env bash
# Usage: acr-login.sh REGISTRY
# Exchanges the Entra token of the current Azure CLI session for a registry
# token. "az acr login" would also need a role on the registry resource, which
# the workflow identities do not have. Tokens are masked and never printed.
set -euo pipefail
registry="$1"
entra="$(az account get-access-token --resource https://containerregistry.azure.net --query accessToken --output tsv)"
echo "::add-mask::$entra"
refresh="$(printf '%s' "$entra" |
  curl --silent --show-error --fail --data-urlencode grant_type=access_token \
    --data-urlencode "service=$registry" --data-urlencode "access_token@-" \
    "https://$registry/oauth2/exchange" | jq -r .refresh_token)"
echo "::add-mask::$refresh"
printf '%s' "$refresh" | docker login "$registry" \
  --username 00000000-0000-0000-0000-000000000000 --password-stdin > /dev/null
echo "Signed in to $registry"
