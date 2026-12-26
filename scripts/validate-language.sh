#!/usr/bin/env bash
# Usage: validate-language.sh LANGUAGE VERSION
# A language is supported when builds/LANGUAGE/Dockerfile exists. Its first line
# states the supported version.
set -euo pipefail
builds="$(cd "$(dirname "${BASH_SOURCE[0]}")/../builds" && pwd)"
language="$1" version="$2"

supported_version() { sed -n '1s/^# golden-path-version: //p' "$builds/$1/Dockerfile"; }

supported=""
for file in "$builds"/*/Dockerfile; do
  name="$(basename "$(dirname "$file")")"
  supported+="${supported:+, }$name $(supported_version "$name")"
done

# The pattern also stops path tricks such as "../other".
if [[ ! "$language" =~ ^[a-z][a-z0-9]*$ || ! -f "$builds/$language/Dockerfile" ]]; then
  echo "::error::Unsupported language. Supported: $supported"
  exit 1
fi
if [[ "$version" != "$(supported_version "$language")" ]]; then
  echo "::error::Unsupported $language version. Supported: $supported"
  exit 1
fi
echo "Using $language $version"
