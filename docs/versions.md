# Versions du POC — version publique

> Version assainie. Les valeurs entre `<...>` sont des placeholders à adapter. Aucun identifiant, token ou secret n'est inclus.

## Environnement inventorié

| Composant | Version / état |
|---|---|
| Kubernetes | v1.37.4 sur trois nœuds AMD64 Ready |
| Talos / containerd | v1.14.8 / 2.3.8 |
| Cilium | v1.20.5 |
| local-path | v0.0.35, `WaitForFirstConsumer` |
| Argo CD | Volontairement arrêté ; ne pas le réactiver |
| Helm | v3.22.2, SHA-256 vérifié |
| `kubectl` | v1.37.4, Kustomize v5.8.1 |

L'espace disque disponible sur `<NODE_APP>` est largement supérieur aux 2 Gi du POC.

## Versions choisies et épinglées

| Composant | Choix |
|---|---|
| OpenBao | Application v2.7.4, chart 0.30.9 |
| Image OpenBao | `quay.io/openbao/openbao:2.7.4@sha256:6e7c059d654591ae0bc342e9d86d7f8e8c63ecc3353d1b7ea9087da302969908` |
| Digest OpenBao Linux AMD64 | `sha256:e4041d79e8d97bb94101afcaf3aee114717f4173ca2c68576ef6c815aaa5475f` |
| PostgreSQL | 18.7 |
| Image PostgreSQL | `postgres:18.7-trixie@sha256:5bf055c7e002b432aea71501b03b09c53097f68e4456a87529efb48637fae579` |
| Digest PostgreSQL Linux AMD64 | `sha256:07315615d76e42127d2030b527f049d8a0af49e64f2b6fe6fcde26f9ce4bf786` |
| CLI OpenBao | `bao` v2.7.4 installé localement, archive Linux ARM64 SHA-256 `983ce6e4c9bc431d2f8767f72286bb4989859c3526ecc30c529d2c36a7c098b8` ; tests cluster restant à faire |
| DBeaver | Community Edition 26.3.0 sur macOS |
| Plugin DBeaver | `premium-minds/dbeaver-vault` build 1.0.0.202612110155 |
| IntelliJ | Hors POC et non validé |

Le chart OpenBao 0.30.9 a été inspecté avec `helm show chart`/`helm show values` et passe `helm lint`. Les manifests OCI multi-architecture contiennent bien une image Linux AMD64 pour OpenBao et PostgreSQL.

## Exploitation

- Token utilisateur : `~/.config/talk-openbao/token` en `0600`, répertoire `0700` ; Windows `%LOCALAPPDATA%\talk-openbao\token` avec ACL utilisateur. Ne pas réutiliser `~/.vault-token`.
- Aucune sauvegarde, aucun wildcard, aucun cert-manager et aucun identifiant DNS ne sont nécessaires pour ce POC en port-forward.
- Accès de reconnaissance supprimé ; namespace `talk-openbao` conservé.
