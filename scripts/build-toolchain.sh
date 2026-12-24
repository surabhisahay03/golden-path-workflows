#!/usr/bin/env bash
# Usage: build-toolchain.sh LANGUAGE
# Builds the stage that contains make and the language tools. The build context
# is the platform directory, so no application file is involved.
set -euo pipefail
build="$(cd "$(dirname "${BASH_SOURCE[0]}")/../builds/$1" && pwd)"
docker build --target toolchain --tag toolchain --file "$build/Dockerfile" "$build"
