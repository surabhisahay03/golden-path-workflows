#!/usr/bin/env bash
# Usage: smoke-test.sh TAG
# Starts the image with a read-only file system and no capabilities, then calls
# the health endpoint.
set -euo pipefail
id="$(docker run --detach --read-only --cap-drop ALL \
  --security-opt no-new-privileges --publish 127.0.0.1:8080:8080 "$1")"
trap 'docker rm --force "$id" > /dev/null' EXIT

[[ "$(docker exec "$id" id -u)" != "0" ]] || { echo "::error::The image runs as root."; exit 1; }
for _ in {1..20}; do
  if curl --silent --fail http://127.0.0.1:8080/healthz; then echo; exit 0; fi
  sleep 0.5
done
docker logs "$id"
echo "::error::The image did not become healthy."
exit 1
