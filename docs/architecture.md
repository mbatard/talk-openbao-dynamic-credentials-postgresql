# Architecture du POC — version publique

> Version assainie. Les valeurs entre `<...>` sont des placeholders à adapter. La référence opérationnelle est `docs/poc-plan.md`.

## Principe

Déployer uniquement dans `talk-openbao` :

- OpenBao standalone PebbleDB mono-replica persistant, hors dev mode ;
- PostgreSQL dédié mono-replica, base `mission_demo` et schéma `mission` ;
- authentification `userpass` avec identités fictives ;
- accès local par `port-forward`, Services ClusterIP et `CiliumNetworkPolicy` uniquement ;
- aucune exposition publique, aucun Authelia/OIDC, aucune sauvegarde et aucun TLS dans les pods pour ce POC.

Pas de HA, pas de Longhorn, pas de modification Talos, pas d'injector, pas de CSI ou d'operator supplémentaire. Argo CD reste arrêté : le déploiement initial est **Helm manuel** avec versions et digests épinglés.

## Placement et budget

| Composant | Placement | Requests | Limits | Stockage |
|---|---|---:|---:|---:|
| OpenBao | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` |
| PostgreSQL | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` |
| **Total** | — | **`200m`, `256Mi`** | **`500m`, `512Mi`** | **`2Gi`** |

Ce dimensionnement est réservé à un lab jetable surveillé, pas à la production.

## Réseau

- Admin/Mac → `port-forward` vers les pods OpenBao `8200` et PostgreSQL `5432`.
- OpenBao → CoreDNS `53/UDP+TCP`, puis PostgreSQL `5432/TCP` en SCRAM sans TLS interne.
- Kubelet/port-forward depuis l'hôte local du pod via l'entité Cilium `host`, à valider après déploiement.
- Default-deny sur tout le namespace ; aucune règle générique donnant aux pods un accès à OpenBao.
- PostgreSQL n'a aucune egress ajoutée et n'est jamais publié.

Sont exclus : Traefik, HAProxy, DNS public, OIDC, cert-manager, accès Internet depuis les pods et flux TLS dans les pods.

## Configuration OpenBao

- Chart `0.30.9`, application `2.7.4`, image épinglée par digest multi-architecture ; digest Linux AMD64 documenté dans `docs/versions.md`.
- Standalone mono-replica, `server.ha.enabled: false`, dev mode désactivé.
- Listener HTTP dans le pod uniquement pour les flux Cilium et le port-forward ; il ne peut pas être lié à loopback sans casser le port-forward. Aucun `BAO_SKIP_VERIFY`.
- Injector, CSI, snapshot agent, authDelegator et serviceDiscovery désactivés ; audit désactivé et aucun PVC audit.
- PVC de données `1Gi` en `local-path`, retention `Retain`, nodeSelector sur `<NODE_APP>`.
- ServiceAccount dédié sans automount, seccomp et capacités retirées.
- Readiness stricte ; liveness avec `sealedcode=204&uninitcode=204` pour permettre l'initialisation et l'unseal manuel sans boucle de redémarrage.
- Clés d'unseal et token root hors Git/logs, token opérateur dédié. Le hook Helm de test n'est pas exécuté.

## Configuration PostgreSQL

- Image `postgres:18.7-trixie` épinglée par digest, StatefulSet mono-replica et Service ClusterIP.
- SCRAM sans `trust` ni TLS interne, déviation acceptée pour ce POC jetable.
- `bao_manager` avec `CREATEROLE` mais sans superuser et sans hériter des groupes métier ; il administre seulement `mission_ro` et `mission_rw`.
- Secret de bootstrap hors Git avec deux clés explicites, automount du ServiceAccount désactivé.
- Tables et données fictives uniquement ; droits RO/RW et privilèges par défaut testés localement.

## Exploitation

- Token utilisateur dans `~/.config/talk-openbao/token`, jamais dans `~/.vault-token` ou un fichier de production.
- Aucune sauvegarde pendant le POC : reconstruction par les manifests/scripts, déviation acceptée pour ce périmètre jetable.
- Nettoyage de l'accès de reconnaissance terminé ; namespace `talk-openbao` conservé.
