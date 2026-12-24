#!/usr/bin/env bash
# Usage: install-tool.sh TOOL
# Installs a pinned release binary after checking its SHA-256. A changed or
# replaced release file does not match the recorded value and is refused.
set -euo pipefail
base="https://github.com"
case "$1" in
  trivy)
    url="$base/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz"
    sha="c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6" ;;
  hadolint)
    url="$base/hadolint/hadolint/releases/download/v2.17.0/hadolint-linux-x86_64"
    sha="f6b18723466c74b16396a3d9a7018a7822592978a7246ddb6f4e2de1357706b3" ;;
  actionlint)
    url="$base/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz"
    sha="8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8" ;;
  zizmor)
    url="$base/zizmorcore/zizmor/releases/download/v1.33.1/zizmor-x86_64-unknown-linux-gnu.tar.gz"
    sha="3e6a301c7a820a2501915f5a9de8c0486da82bdec7965f068477538a98743d43" ;;
  cosign)
    url="$base/sigstore/cosign/releases/download/v3.1.7/cosign-linux-amd64"
    sha="51c91de4d1a42872db0067b48518175e8cb08f6c1d53c21bdc8cb1c552f53afe" ;;
  crane)
    url="$base/google/go-containerregistry/releases/download/v0.22.1/go-containerregistry_Linux_x86_64.tar.gz"
    sha="0ab7a1d6932a213aed964ce97666c3077fe691c8606413674a8b3e0b9ec4cda0" ;;
  *) echo "Unknown tool: $1"; exit 2 ;;
esac

bin="${INSTALL_DIR:-$HOME/.local/bin}"
work="$(mktemp -d)"
trap 'rm -rf "${work:?}"' EXIT
mkdir -p "$bin"
curl --silent --show-error --fail --location --retry 3 --output "$work/download" "$url"
echo "$sha  $work/download" | sha256sum --check --quiet
if [[ "$url" == *.tar.gz ]]; then
  tar --extract --gzip --file "$work/download" --directory "$work"
else
  mv "$work/download" "$work/$1"
fi
install --mode 0755 "$work/$1" "$bin/$1"
if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$bin" >> "$GITHUB_PATH"; fi
