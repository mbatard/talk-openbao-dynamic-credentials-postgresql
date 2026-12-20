#!/usr/bin/env bash
# Installe le CLI OpenBao v2.7.4 Linux ARM64 sans modifier le cluster.
set -Eeuo pipefail
set +x

VERSION="${1:-}"
[[ "$VERSION" == "v2.7.4" ]] || {
  printf 'Usage: %s v2.7.4\n' "$0" >&2
  exit 2
}

case "$(uname -s)-$(uname -m)" in
  Linux-aarch64|Linux-arm64) ;;
  *)
    printf 'ERREUR: ce script est limité au sandbox Linux ARM64.\n' >&2
    exit 1
    ;;
esac

INSTALL_DIR="${HOME}/.local/bin"
TARGET="${INSTALL_DIR}/bao"
if [[ -x "$TARGET" && ! -L "$TARGET" ]]; then
  CURRENT=$("$TARGET" version)
  [[ "$CURRENT" == OpenBao\ v2.7.4\ * ]] || {
    printf 'ERREUR: une autre version de bao existe déjà dans %s.\n' "$TARGET" >&2
    exit 1
  }
  printf 'OK: bao v2.7.4 déjà installé dans %s ; aucun écrasement.\n' "$TARGET"
  exit 0
fi
[[ ! -e "$TARGET" && ! -L "$TARGET" ]] || {
  printf 'ERREUR: %s existe déjà ; aucun écrasement.\n' "$TARGET" >&2
  exit 1
}

ARCHIVE="openbao_2.7.4_linux_arm64.tar.gz"
EXPECTED_SHA256="983ce6e4c9bc431d2f8767f72286bb4989859c3526ecc30c529d2c36a7c098b8"
URL="https://github.com/openbao/openbao/releases/download/v2.7.4/${ARCHIVE}"
TMP_DIR=$(mktemp -d "/tmp/opencode/bao-${VERSION}.XXXXXX")
trap 'rm -rf -- "$TMP_DIR"' EXIT

curl --fail --silent --show-error --location --max-time 300 \
  "$URL" --output "$TMP_DIR/$ARCHIVE"
(
  cd "$TMP_DIR"
  printf '%s  %s\n' "$EXPECTED_SHA256" "$ARCHIVE" | sha256sum --check
  tar -xzf "$ARCHIVE" bao
)

mkdir -p "$INSTALL_DIR"
install -m 0755 "$TMP_DIR/bao" "$TARGET"
"$TARGET" version
