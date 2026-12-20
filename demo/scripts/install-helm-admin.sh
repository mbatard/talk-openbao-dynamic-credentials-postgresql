#!/usr/bin/env bash
# Installe une version Helm côte à côte sur le poste admin, sans écraser l'existant.
set -euo pipefail
set +x

VERSION="${1:-}"
if [[ ! "$VERSION" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  printf 'Usage: %s vX.Y.Z\n' "$0" >&2
  exit 2
fi

case "$(uname -s)-$(uname -m)" in
  Linux-x86_64|Linux-amd64)
    ARCH="amd64"
    ;;
  Linux-aarch64|Linux-arm64)
    ARCH="arm64"
    ;;
  *)
    printf 'ERREUR: architecture non prise en charge : %s %s\n' "$(uname -s)" "$(uname -m)" >&2
    exit 1
    ;;
esac

TARGET="/usr/local/bin/helm-${VERSION}"
if [[ -e "$TARGET" ]]; then
  printf 'ERREUR: %s existe déjà ; aucune écrasement.\n' "$TARGET" >&2
  exit 1
fi
if [[ ! -d /usr/local/bin || ! -w /usr/local/bin ]]; then
  printf 'ERREUR: /usr/local/bin n’est pas accessible en écriture.\n' >&2
  exit 1
fi

ARCHIVE="helm-${VERSION}-linux-${ARCH}.tar.gz"
TMP_DIR=$(mktemp -d "/tmp/helm-${VERSION}.XXXXXX")
trap 'rm -rf "$TMP_DIR"' EXIT

curl --fail --silent --show-error --location --max-time 180 \
  "https://get.helm.sh/${ARCHIVE}" --output "${TMP_DIR}/${ARCHIVE}"
curl --fail --silent --show-error --location --max-time 30 \
  "https://get.helm.sh/${ARCHIVE}.sha256sum" --output "${TMP_DIR}/${ARCHIVE}.sha256sum"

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

install -m 0755 "${TMP_DIR}/linux-${ARCH}/helm" "$TARGET"
"$TARGET" version --short
printf 'Helm installé côte à côte : %s\n' "$TARGET"
