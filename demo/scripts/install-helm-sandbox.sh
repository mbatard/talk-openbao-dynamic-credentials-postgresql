#!/usr/bin/env bash
# Installe Helm épinglé dans le sandbox Linux ARM64, sans modifier le cluster.
set -euo pipefail
set +x

VERSION="${1:-}"
if [[ ! "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf 'Usage: %s vX.Y.Z\n' "$0" >&2
  exit 2
fi

case "$(uname -s)-$(uname -m)" in
  Linux-aarch64|Linux-arm64)
    ARCH="arm64"
    ;;
  *)
    printf 'ERREUR: ce script est limité au sandbox Linux ARM64.\n' >&2
    exit 1
    ;;
esac

ARCHIVE="helm-${VERSION}-linux-${ARCH}.tar.gz"
BASE_URL="https://get.helm.sh"
TMP_DIR=$(mktemp -d "/tmp/opencode/helm-${VERSION}.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT

curl --fail --silent --show-error --location --max-time 180 \
  "${BASE_URL}/${ARCHIVE}" --output "${TMP_DIR}/${ARCHIVE}"
curl --fail --silent --show-error --location --max-time 30 \
  "${BASE_URL}/${ARCHIVE}.sha256sum" --output "${TMP_DIR}/${ARCHIVE}.sha256sum"

EXPECTED_SHA256=$(awk 'NR == 1 {print $1}' "${TMP_DIR}/${ARCHIVE}.sha256sum")
if [[ ! "$EXPECTED_SHA256" =~ ^[[:xdigit:]]{64}$ ]]; then
  printf 'ERREUR: checksum SHA-256 invalide.\n' >&2
  exit 1
fi

(
  cd "$TMP_DIR"
  printf '%s  %s\n' "$EXPECTED_SHA256" "$ARCHIVE" | sha256sum --check
  tar -xzf "$ARCHIVE"
)

INSTALL_DIR="${HOME}/.local/bin"
mkdir -p "$INSTALL_DIR"
install -m 0755 "${TMP_DIR}/linux-${ARCH}/helm" "${INSTALL_DIR}/helm"
"${INSTALL_DIR}/helm" version --short
