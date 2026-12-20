#!/usr/bin/env bash
# À exécuter sur le poste d'administration, jamais avec le kubeconfig de reconnaissance.
# Crée un accès one-shot après validation explicite via --apply.
# Exemple public assaini : remplacer <CLUSTER_CONTEXT> et les autres placeholders avant usage.
set -euo pipefail
set +x

EXPECTED_CONTEXT="admin@<CLUSTER_CONTEXT>"
NAMESPACE="talk-openbao"
SERVICE_ACCOUNT="talk-recon"
RECON_CONTEXT="talk-openbao-recon"
TOKEN_DURATION="1h"

fail() {
  printf 'ERREUR: %s\n' "$*" >&2
  exit 1
}

[[ $# -eq 1 && "${1:-}" == "--apply" ]] || \
  fail "Ajoutez explicitement --apply après avoir validé les ressources créées."
: "${TALK_CONTEXT:?Définissez TALK_CONTEXT=admin@<CLUSTER_CONTEXT>}"
[[ "$TALK_CONTEXT" == "$EXPECTED_CONTEXT" ]] || \
  fail "Contexte demandé inattendu : $TALK_CONTEXT"

command -v kubectl >/dev/null 2>&1 || fail "kubectl est introuvable."

SCRIPT_DIR=$(CDPATH= cd "$(dirname "$0")" && pwd)
PROJECT_ROOT=$(CDPATH= cd "$SCRIPT_DIR/../.." && pwd)
NAMESPACE_MANIFEST="${TALK_NAMESPACE_MANIFEST:-${PROJECT_ROOT}/demo/kubernetes/access/namespace.yaml}"
RBAC_MANIFEST="${TALK_RBAC_MANIFEST:-${TALK_MANIFEST:-${PROJECT_ROOT}/demo/kubernetes/access/recon-rbac.yaml}}"
OUTPUT_DIR="${TALK_OUTPUT_DIR:-${HOME}/.config/talk-openbao}"
OUTPUT_FILE="${OUTPUT_DIR}/recon.kubeconfig"

[[ -f "$NAMESPACE_MANIFEST" ]] || fail "Manifeste du namespace introuvable : $NAMESPACE_MANIFEST"
[[ -f "$RBAC_MANIFEST" ]] || fail "Manifeste RBAC introuvable : $RBAC_MANIFEST"
[[ ! -L "$OUTPUT_DIR" ]] || fail "Le répertoire de sortie ne doit pas être un lien symbolique."
[[ ! -e "$OUTPUT_FILE" && ! -L "$OUTPUT_FILE" ]] || \
  fail "Le fichier $OUTPUT_FILE existe déjà ; aucun écrasement automatique."

CURRENT_CONTEXT=$(kubectl config current-context)
[[ "$CURRENT_CONTEXT" == "$EXPECTED_CONTEXT" ]] || \
  fail "Le contexte courant est $CURRENT_CONTEXT, attendu : $EXPECTED_CONTEXT."

kubectl create token --help >/dev/null 2>&1 || \
  fail "kubectl create token est indisponible ; ne pas utiliser de token legacy."

# Ces vérifications empêchent de réutiliser ou modifier des ressources existantes.
kubectl --context "$EXPECTED_CONTEXT" get namespace "$NAMESPACE" >/dev/null 2>&1 && \
  fail "Le namespace $NAMESPACE existe déjà ; arrêt pour éviter toute réutilisation."
kubectl --context "$EXPECTED_CONTEXT" get clusterrole talk-openbao-recon >/dev/null 2>&1 && \
  fail "Le ClusterRole talk-openbao-recon existe déjà."
kubectl --context "$EXPECTED_CONTEXT" get clusterrolebinding talk-openbao-recon >/dev/null 2>&1 && \
  fail "Le ClusterRoleBinding talk-openbao-recon existe déjà."

# Seules l'URL du serveur et la CA publique sont extraites ; aucune donnée d'authentification administrateur n'est copiée.
SERVER=$(kubectl --context "$EXPECTED_CONTEXT" config view --minify --raw --flatten \
  -o jsonpath='{.clusters[0].cluster.server}')
CA_DATA=$(kubectl --context "$EXPECTED_CONTEXT" config view --minify --raw --flatten \
  -o jsonpath='{.clusters[0].cluster.certificate-authority-data}')
INSECURE=$(kubectl --context "$EXPECTED_CONTEXT" config view --minify \
  -o jsonpath='{.clusters[0].cluster.insecure-skip-tls-verify}')

[[ "$SERVER" == https://* ]] || fail "L'URL du serveur Kubernetes doit être en HTTPS."
[[ -n "$CA_DATA" ]] || fail "La CA du cluster n'a pas pu être intégrée au kubeconfig."
[[ "$INSECURE" != "true" ]] || fail "insecure-skip-tls-verify est interdit."

mkdir -p "$OUTPUT_DIR"
chmod 700 "$OUTPUT_DIR"
umask 077
TMP_FILE=""
TOKEN=""
NAMESPACE_ATTEMPTED=false
cleanup() {
  local status=$?
  if [[ -n "${TMP_FILE:-}" ]]; then
    rm -f "$TMP_FILE" || true
  fi
  if [[ $status -ne 0 && "$NAMESPACE_ATTEMPTED" == true ]]; then
    printf 'ATTENTION: la création du namespace a été tentée et a pu aboutir partiellement. Ne relancez pas le script ; faites valider un nettoyage ciblé.\n' >&2
  fi
  unset TOKEN
  return "$status"
}
trap cleanup EXIT

# Un namespace créé en dry-run n'existe pas pour les documents suivants.
# Il faut donc le créer réellement avant de valider les ressources namespacées.
printf 'Validation du namespace avec server dry-run dans le contexte %s.\n' "$EXPECTED_CONTEXT"
kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s \
  apply --dry-run=server --validate=true -f "$NAMESPACE_MANIFEST"

printf 'Création du namespace dédié %s.\n' "$NAMESPACE"
NAMESPACE_ATTEMPTED=true
kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s apply -f "$NAMESPACE_MANIFEST"

printf 'Validation du RBAC avec server dry-run dans le contexte %s.\n' "$EXPECTED_CONTEXT"
kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s \
  apply --dry-run=server --validate=true -f "$RBAC_MANIFEST"

printf 'Création du ServiceAccount et du RBAC de reconnaissance.\n'
kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s apply -f "$RBAC_MANIFEST"

# Le token est capturé en mémoire et écrit directement dans un fichier privé.
TOKEN=$(kubectl --context "$EXPECTED_CONTEXT" --request-timeout=30s \
  --namespace "$NAMESPACE" create token "$SERVICE_ACCOUNT" --duration="$TOKEN_DURATION")
[[ -n "$TOKEN" ]] || fail "Le token retourné est vide."

TMP_FILE=$(mktemp "${OUTPUT_DIR}/recon.kubeconfig.tmp.XXXXXX")
cat > "$TMP_FILE" <<EOF
apiVersion: v1
kind: Config
preferences: {}
clusters:
  - name: talos-recon
    cluster:
      server: ${SERVER}
      certificate-authority-data: ${CA_DATA}
contexts:
  - name: ${RECON_CONTEXT}
    context:
      cluster: talos-recon
      user: ${RECON_CONTEXT}
      namespace: ${NAMESPACE}
current-context: ${RECON_CONTEXT}
users:
  - name: ${RECON_CONTEXT}
    user:
      token: ${TOKEN}
EOF
chmod 600 "$TMP_FILE"
mv "$TMP_FILE" "$OUTPUT_FILE"
TMP_FILE=""
unset TOKEN

[[ $(kubectl --kubeconfig "$OUTPUT_FILE" config current-context) == "$RECON_CONTEXT" ]] || \
  fail "Le contexte du nouveau kubeconfig est incorrect."

READY=false
for attempt in 1 2 3 4 5 6 7 8 9 10; do
  if kubectl --kubeconfig "$OUTPUT_FILE" --request-timeout=10s get nodes -o name >/dev/null 2>&1; then
    READY=true
    break
  fi
  sleep 3
done
[[ "$READY" == true ]] || fail "La lecture des nœuds avec le nouveau compte échoue."

assert_allowed() {
  local label="$1"
  shift
  local answer
  answer=$("$@" 2>/dev/null || true)
  [[ "$answer" == "yes" ]] || fail "$label : autorisation inattendue ($answer)."
  printf 'OK — %s\n' "$label"
}

assert_denied() {
  local label="$1"
  shift
  local answer
  answer=$("$@" 2>/dev/null || true)
  [[ "$answer" == "no" ]] || fail "$label : résultat inattendu ($answer)."
  printf 'OK — %s\n' "$label"
}

assert_allowed "lecture des nœuds autorisée" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i get nodes
assert_allowed "inventaire des pods autorisé" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i list pods --all-namespaces
assert_denied "lecture des Secrets refusée" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i get secrets --all-namespaces
assert_denied "lecture des ConfigMaps refusée" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i get configmaps --all-namespaces
assert_denied "création de pods refusée" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i create pods --namespace "$NAMESPACE"
assert_denied "création de namespaces refusée" \
  kubectl --kubeconfig "$OUTPUT_FILE" auth can-i create namespaces

printf 'Kubeconfig créé : %s (mode 0600, token durée demandée : %s).\n' "$OUTPUT_FILE" "$TOKEN_DURATION"
printf 'Ne copiez pas son contenu dans un échange et supprimez-le après la reconnaissance.\n'
