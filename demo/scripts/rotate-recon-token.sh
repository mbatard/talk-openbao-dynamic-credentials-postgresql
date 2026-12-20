#!/usr/bin/env bash
# Renouvelle le token du compte de reconnaissance sans afficher de secret.
# À exécuter sur le poste administrateur avec son kubeconfig admin existant.
# Exemple public assaini : remplacer <CLUSTER_CONTEXT> et les autres placeholders avant usage.
set -euo pipefail
set +x

EXPECTED_CONTEXT="admin@<CLUSTER_CONTEXT>"
EXPECTED_RECON_CONTEXT="talk-openbao-recon"
EXPECTED_NAMESPACE="talk-openbao"
SERVICE_ACCOUNT="talk-recon"
TOKEN_DURATION="1h"
OUTPUT_FILE="${TALK_KUBECONFIG:-${HOME}/.config/talk-openbao/recon.kubeconfig}"

fail() {
  printf 'ERREUR: %s\n' "$*" >&2
  exit 1
}

[[ $# -eq 1 && "${1:-}" == "--apply" ]] || \
  fail "Ajoutez explicitement --apply après validation du renouvellement."
: "${TALK_CONTEXT:?Définissez TALK_CONTEXT=admin@<CLUSTER_CONTEXT>}"
[[ "$TALK_CONTEXT" == "$EXPECTED_CONTEXT" ]] || fail "Contexte administrateur inattendu."
command -v kubectl >/dev/null 2>&1 || fail "kubectl est introuvable."
[[ -f "$OUTPUT_FILE" && ! -L "$OUTPUT_FILE" ]] || \
  fail "Kubeconfig de reconnaissance absent ou lien symbolique : $OUTPUT_FILE"

[[ $(kubectl config current-context) == "$EXPECTED_CONTEXT" ]] || \
  fail "Le contexte courant n'est pas $EXPECTED_CONTEXT."
[[ $(kubectl --kubeconfig "$OUTPUT_FILE" config current-context) == "$EXPECTED_RECON_CONTEXT" ]] || \
  fail "Le kubeconfig existant n'a pas le contexte $EXPECTED_RECON_CONTEXT."

CLUSTER_NAME=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify \
  -o jsonpath='{.contexts[0].context.cluster}')
USER_NAME=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify \
  -o jsonpath='{.contexts[0].context.user}')
NAMESPACE=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify \
  -o jsonpath='{.contexts[0].context.namespace}')
SERVER=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify --raw \
  -o jsonpath='{.clusters[0].cluster.server}')
CA_DATA=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify --raw \
  -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
TLS_SERVER_NAME=$(kubectl --kubeconfig "$OUTPUT_FILE" config view --minify --raw \
  -o jsonpath='{.clusters[0].cluster.tls-server-name}')

[[ "$NAMESPACE" == "$EXPECTED_NAMESPACE" ]] || fail "Namespace inattendu : $NAMESPACE"
[[ "$SERVER" == https://* ]] || fail "Le serveur doit être en HTTPS."
[[ -n "$CA_DATA" ]] || fail "La CA existante est absente."
[[ -n "$CLUSTER_NAME" && -n "$USER_NAME" ]] || fail "Cluster ou utilisateur absent du kubeconfig."

OUTPUT_DIR=$(dirname "$OUTPUT_FILE")
[[ ! -L "$OUTPUT_DIR" ]] || fail "Le répertoire de sortie ne doit pas être un lien symbolique."
umask 077
TMP_FILE=""
TOKEN=""
cleanup() {
  if [[ -n "${TMP_FILE:-}" ]]; then
    rm -f "$TMP_FILE" || true
  fi
  unset TOKEN
}
trap cleanup EXIT

TOKEN=$(kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s \
  --namespace "$EXPECTED_NAMESPACE" create token "$SERVICE_ACCOUNT" --duration="$TOKEN_DURATION")
[[ -n "$TOKEN" ]] || fail "Le token retourné est vide."

TLS_CONFIG=""
if [[ -n "$TLS_SERVER_NAME" ]]; then
  TLS_CONFIG="      tls-server-name: ${TLS_SERVER_NAME}"
fi

TMP_FILE=$(mktemp "${OUTPUT_DIR}/recon.kubeconfig.tmp.XXXXXX")
cat > "$TMP_FILE" <<EOF
apiVersion: v1
kind: Config
preferences: {}
clusters:
  - name: ${CLUSTER_NAME}
    cluster:
      server: ${SERVER}
      certificate-authority-data: ${CA_DATA}
${TLS_CONFIG}
contexts:
  - name: ${EXPECTED_RECON_CONTEXT}
    context:
      cluster: ${CLUSTER_NAME}
      user: ${USER_NAME}
      namespace: ${NAMESPACE}
current-context: ${EXPECTED_RECON_CONTEXT}
users:
  - name: ${USER_NAME}
    user:
      token: ${TOKEN}
EOF
chmod 600 "$TMP_FILE"

# Ne remplacer l'ancien fichier qu'après une connexion réussie avec le nouveau token.
kubectl --kubeconfig "$TMP_FILE" --request-timeout=20s version
[[ $(kubectl --kubeconfig "$TMP_FILE" --request-timeout=15s auth can-i get nodes 2>/dev/null) == "yes" ]] || \
  fail "Le nouveau token ne permet pas la lecture des nœuds."

mv "$TMP_FILE" "$OUTPUT_FILE"
TMP_FILE=""
unset TOKEN
chmod 600 "$OUTPUT_FILE"
printf 'Token renouvelé dans %s (durée demandée : %s).\n' "$OUTPUT_FILE" "$TOKEN_DURATION"
printf 'L’ancien token n’est pas révoqué par cette opération ; la révocation du ServiceAccount reste nécessaire au nettoyage.\n'
