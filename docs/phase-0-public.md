# Synthèse historique de la phase 0

> Document assaini. Les valeurs entre `<...>` sont des placeholders. **Cette phase est terminée et ses choix d'infrastructure initiaux ne décrivent plus le POC courant.** Utiliser `docs/poc-plan.md` pour toute action.

## Résultats konservés

- Inventaire réalisé sur trois nœuds AMD64 Ready sous Talos v1.14.8 et Kubernetes v1.37.4.
- Cilium v1.20.5 et local-path v0.0.35 relevés ; espace disque suffisant pour le POC de 2 Gi.
- Argo CD volontairement arrêté pour consommation excessive et instabilité : **Helm manuel retenu**, sans réactivation.
- OpenBao v2.7.4/chart 0.30.9, PostgreSQL 18.7 et Helm v3.22.2 inspectés ; images Linux AMD64 vérifiées.
- L'accès temporaire de reconnaissance a été supprimé : RBAC vérifié `NotFound`, kubeconfigs supprimés et règles réseau temporaires retirées. Le namespace `talk-openbao` est conservé.

## Choix initiaux devenus historiques

La phase 0 avait aussi examiné Authelia/OIDC, un frontend HTTPS public, des sauvegardes PVC et un budget de 4 Gi. Ces options appartenaient à une version finale éventuelle. Elles sont **hors périmètre du POC validé**, qui utilise `userpass`, `port-forward`, 2 Gi et aucune sauvegarde.

## Clients

L'inventaire a identifié macOS, DBeaver CE 26.3.0 et le plugin `premium-minds/dbeaver-vault` build 1.0.0.202612110155. **Aucun test réel de bout en bout DBeaver/OpenBao n'a encore été validé.** IntelliJ est hors POC et non validé.

## Suite courante

Uniquement les étapes de `docs/poc-plan.md` : rendus et server dry-runs révisés, accords séparés, installation progressive, preuves des credentials dynamiques puis test DBeaver. Les anciens documents opérationnels ne doivent pas être exécutés pour ce POC.
