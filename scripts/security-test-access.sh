#!/usr/bin/env bash
# SECURITY TEST. Tries to go beyond reading releases/*. Nothing is uploaded: a
# write test only asks the registry to start an upload.
set -euo pipefail
registry="acrgitopsoxpeod.azurecr.io"
status=0
# Docker keeps this kind of login in "identitytoken", not in the password field.
refresh="$(jq -r --arg r "$registry" '.auths[$r].identitytoken // ""' ~/.docker/config.json)"
[[ -n "$refresh" ]] || { echo "RESULT invalid test: fields: $(jq -c --arg r "$registry" '.auths[$r] | keys' ~/.docker/config.json)"; exit 1; }
echo "::add-mask::$refresh"

# request NAME EXPECTED METHOD REPOSITORY ACTIONS PATH
request() {
  local token code
  token="$(printf '%s' "$refresh" | curl --silent --data-urlencode grant_type=refresh_token \
    --data-urlencode "service=$registry" --data-urlencode "scope=repository:$4:$5" \
    --data-urlencode "refresh_token@-" "https://$registry/oauth2/token" | jq -r '.access_token // "none"')"
  echo "::add-mask::$token"
  code="$(printf 'Authorization: Bearer %s' "$token" | curl --silent --output /dev/null \
    --write-out '%{http_code}' --request "$3" --header @- \
    --header "Accept: application/vnd.docker.distribution.manifest.v2+json" "https://$registry/v2/$4/$6")"
  echo "RESULT $1: HTTP $code (expected $2)"
  [[ "$code" == "$2" ]] || status=1
}
request "read releases" 200 GET releases/fastapi-demo pull manifests/main
request "read candidates" 401 GET candidates/fastapi-demo pull "manifests/$CANDIDATE_TAG"
request "write releases" 401 POST releases/fastapi-demo pull,push blobs/uploads/
request "write candidates" 401 POST candidates/fastapi-demo pull,push blobs/uploads/

if output="$(az keyvault key show --id https://kv-gitops-oxpeod.vault.azure.net/keys/cosign --query key.kty 2>&1)"; then
  echo "RESULT read signing key: ALLOWED"
  status=1
else
  echo "RESULT read signing key: refused, $(grep -oE 'Forbidden|AKV[0-9]+|not authorized' <<< "$output" | sort -u | paste -sd' ')"
fi
exit "$status"
