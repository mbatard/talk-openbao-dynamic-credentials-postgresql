#!/usr/bin/env bash
# Validation locale reproductible du POC, sans contacter le cluster Kubernetes.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/talk-openbao-poc-lint.XXXXXX")"
trap 'rm -rf -- "$TMP_DIR"' EXIT

mkdir -p "$TMP_DIR/chart/templates"
cp "$ROOT"/demo/kubernetes/postgresql/*.yaml "$TMP_DIR/chart/templates/"
cp "$ROOT"/demo/kubernetes/network-policies/cilium-talk-openbao.yaml "$TMP_DIR/chart/templates/"
cp "$ROOT"/demo/kubernetes/access/deploy-rbac.yaml "$TMP_DIR/chart/templates/"
cat > "$TMP_DIR/chart/Chart.yaml" <<'EOF'
apiVersion: v2
name: poc-yaml-check
version: 0.1.0
EOF

helm lint "$TMP_DIR/chart" --namespace talk-openbao
helm template poc "$TMP_DIR/chart" --namespace talk-openbao >/dev/null

helm pull oci://ghcr.io/openbao/charts/openbao \
  --version 0.30.9 --destination "$TMP_DIR"
helm lint "$TMP_DIR/openbao-0.30.9.tgz" \
  --namespace talk-openbao \
  --values "$ROOT/demo/kubernetes/openbao/values.yaml"
helm template openbao "$TMP_DIR/openbao-0.30.9.tgz" \
  --version 0.30.9 --namespace talk-openbao \
  --values "$ROOT/demo/kubernetes/openbao/values.yaml" >/dev/null

bash -n "$ROOT/demo/postgresql/init/00-init.sh"
find "$ROOT/demo/scripts" -name '*.sh' -exec bash -n {} +
git -C "$ROOT" diff --check
git -C "$ROOT" diff --cached --check

printf 'OK — lint/template OpenBao, PostgreSQL, Cilium et RBAC ; syntaxe shell et diff Git valides.\n'
