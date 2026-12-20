# Versions et environnement — version publique

> Version assainie. Les valeurs entre `<...>` sont des placeholders à adapter. Aucun identifiant, token ou secret n'est inclus.

## Environnement validé

| Composant | Version / état |
|---|---|
| Kubernetes | v1.37.4 sur trois nœuds AMD64 Ready |
| Talos / containerd | v1.14.8 / 2.3.8 |
| Cilium | v1.20.5 |
| Traefik | v3.7.5, chart 41.0.1 |
| Metrics Server | v0.9.1 |
| local-path | v0.0.35, `WaitForFirstConsumer`, expansion désactivée |
| Argo CD | v3.6.1, chart 10.17.1, volontairement arrêté |
| cert-manager | Absent et non requis dans l'architecture retenue |
| Helm | v3.22.2 sur sandbox et poste admin, SHA-256 vérifié |
| `kubectl` | v1.37.4, Kustomize v5.8.1 |

L'espace disque a été mesuré avec `talosctl mounts` sur `<NODE_IDP>` et `<NODE_APP>` : il est largement supérieur aux 4 Gi proposés. Les pourcentages de limits CPU/mémoire sont documentés dans `docs/architecture.md` et réservent ce dimensionnement à un lab surveillé.

## Versions choisies

| Composant | Choix |
|---|---|
| OpenBao | Application v2.7.4, image `quay.io/openbao/openbao:2.7.4`, chart 0.30.9 |
| PostgreSQL | 18.7, image `postgres:18.7-trixie`, manifeste AMD64 vérifié |
| Authelia | Chart 0.11.23 + application 4.39.24, image `ghcr.io/authelia/authelia:4.39.24` |
| CLI OpenBao | `bao` v2.7.4, installation et tests en phase 1 |
| DBeaver | Community Edition 26.3.0 sur macOS |
| Plugin DBeaver | `premium-minds/dbeaver-vault` build 1.0.0.202612110155 |
| IntelliJ | Reporté faute de licence de test ; ne pas l'annoncer comme validé |

Les charts OpenBao et Authelia ont été inspectés avec `helm show chart` et `helm show values`. Le chart OpenBao 0.30.9 passe `helm lint`. Le chart Authelia 0.11.23 rencontre l'issue #447 sur les références de schéma externes : toute utilisation avec `--skip-schema-validation` reste une déviation documentée soumise à revue et server dry-run.

## Exploitation

- Token utilisateur : `~/.config/talk-openbao/token` en `0600`, répertoire `0700` ; Windows `%LOCALAPPDATA%\talk-openbao\token` avec ACL utilisateur. Ne pas réutiliser `~/.vault-token`.
- Sauvegardes : déviation sans chiffrement acceptée pour le script PVC quotidien, avec copies hors nœud à accès restreint, secrets d'unseal séparés et restauration testée. Le risque de lecture des copies non chiffrées est documenté.
- Wildcard Let's Encrypt renouvelé chaque jour par acme.sh hors cluster, avec déploiement du PEM et reload du proxy. Aucun identifiant DNS dans les pods.
- Accès de reconnaissance supprimé : RBAC vérifié `NotFound`, kubeconfig supprimés et règle réseau temporaire retirée. Le namespace `talk-openbao` est conservé.
