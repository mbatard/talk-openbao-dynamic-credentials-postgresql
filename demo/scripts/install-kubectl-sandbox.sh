#!/usr/bin/env bash
# Installe un kubectl épinglé dans le sandbox Linux ARM64, sans modifier le cluster.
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

BASE_URL="https://dl.k8s.io/release/${VERSION}/bin/linux/${ARCH}"
TMP_DIR=$(mktemp -d "/tmp/opencode/kubectl-${VERSION}.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT

curl --fail --silent --show-error --location --max-time 180 \
  "${BASE_URL}/kubectl" --output "${TMP_DIR}/kubectl"
curl --fail --silent --show-error --location --max-time 30 \
  "${BASE_URL}/kubectl.sha256" --output "${TMP_DIR}/kubectl.sha256"

EXPECTED_SHA256=$(tr -d '[:space:]' < "${TMP_DIR}/kubectl.sha256")
if [[ ! "$EXPECTED_SHA256" =~ ^[[:xdigit:]]{64}$ ]]; then
  printf 'ERREUR: checksum SHA-256 invalide.\n' >&2
  exit 1
fi

(
  cd "$TMP_DIR"
  printf '%s  %s\n' "$EXPECTED_SHA256" kubectl | sha256sum --check
)

INSTALL_DIR="${HOME}/.local/bin"
mkdir -p "$INSTALL_DIR"
install -m 0755 "${TMP_DIR}/kubectl" "${INSTALL_DIR}/kubectl"
"${INSTALL_DIR}/kubectl" version --client
