#!/usr/bin/env bash
# Usage: build-image.sh LANGUAGE APP_DIR TAG
set -euo pipefail
build="$(cd "$(dirname "${BASH_SOURCE[0]}")/../builds/$1" && pwd)"
docker build --target runtime --tag "$3" --file "$build/Dockerfile" "$2"
