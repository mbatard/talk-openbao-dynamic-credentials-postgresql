# Architecture cible — version publique

> Version assainie. Les valeurs entre `<...>` sont des placeholders à adapter.

## Principe

Déployer dans `talk-openbao` et `talk-authelia` :

- OpenBao standalone PebbleDB mono-replica persistant, hors dev mode ;
- PostgreSQL dédié mono-replica, base `mission_demo` et schéma `mission` ;
- Authelia dédié comme IdP OIDC de démonstration avec identités fictives ;
- PVC `local-path` distincts, Service ClusterIP et NetworkPolicies Cilium ;
- aucun LoadBalancer public pour PostgreSQL, aucune administration publique et aucun identifiant DNS dans les pods.

Pas de HA, pas de Longhorn, pas de modification Talos, pas d'injector, pas de CSI ou d'operator supplémentaire sans justification. Argo CD reste arrêté : le déploiement initial est **Helm manuel** avec versions épinglées.

## Placement et budget

| Composant | Placement | Requests | Limits | Stockage |
|---|---|---:|---:|---:|
| OpenBao | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` + audit optionnel `1Gi` |
| PostgreSQL | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` |
| Authelia | `<NODE_IDP>` | `250m`, `256Mi` | `500m`, `512Mi` | SQLite `1Gi`, à mesurer au login |
| **Total** | — | **`450m`, `512Mi`** | **`1 CPU`, `1Gi`** | **`4Gi`** |

Les limits calculées sont élevées sur certains nœuds (CPU et mémoire). Ce dimensionnement est réservé à un lab surveillé et devra être ajusté après les mesures réelles, notamment le login Authelia.

## Réseau et OIDC

- DNS de démonstration : `openbao.example.com` et `authelia.example.com`.
- Frontend HTTPS mutualisé sur 443 conservé, terminaison TLS chez le reverse proxy avec wildcard Let's Encrypt renouvelé hors cluster.
- HTTP restreint ensuite vers Traefik et les pods sur un réseau administré. Cette déviation est compensée par firewall, Cilium deny-by-default, allowlist de chemins, rate limiting, audits et tests de non-régression.
- Split DNS interne vers `<PROXY_INTERNAL_IP>`, fourni par Unbound et validé depuis un pod. Back-channel OpenBao → Authelia via le reverse proxy en hairpin.
- Callbacks : UI `https://openbao.example.com/ui/vault/auth/oidc/oidc/callback`, CLI `http://localhost:8250/oidc/callback`, direct `https://openbao.example.com/v1/auth/oidc/oidc/callback`.
- Routes OIDC désactivées jusqu'à validation de l'ACL back-channel dans `docs/ha-proxy-oidc.md`.

Contrôles publics obligatoires : client OIDC confidentiel avec PKCE S256, tokens utilisateur courts non privilégiés, refus des routes d'administration, PostgreSQL et administration privés, audits sans secrets et révocation testée. Retour au re-chiffrement ou à VPN/allowlist si un contrôle échoue.

## Configuration OpenBao

- Image `quay.io/openbao/openbao:2.7.4`, chart 0.30.9, standalone mono-replica et `server.ha.enabled: false`.
- Listener HTTP uniquement sur les flux internes autorisés par la déviation acceptée ; clients publics exclusivement en HTTPS avec CA vérifiée et `BAO_SKIP_VERIFY` interdit.
- Injector, CSI, snapshot agent, authDelegator et serviceDiscovery désactivés.
- PVC de données et d'audit en `local-path`, retention à revue, nodeSelector sur `<NODE_APP>`.
- UI en ClusterIP, NetworkPolicies dédiées au lieu de la politique large du chart.
- Clés d'unseal et token root hors Git/logs, token opérateur dédié et audit sans raw logging.

## Configuration Authelia

- Chart 0.11.23 + application 4.39.24 sur `<NODE_IDP>`, avec la déviation de schéma documentée dans `docs/validation.md`.
- Deployment mono-replica avec stratégie `Recreate` pour SQLite RWO, `enableServiceLinks: false`, persistence `1Gi` en `local-path`.
- Authentification par fichier avec identités fictives, stockage SQLite local, notifier filesystem et `existingSecret` pour les secrets.
- OIDC et routes publiques désactivés pendant le POC privé ; activation seulement en phase 6 après les contrôles.
- Mémoire à mesurer lors d'un login : la FAQ et la configuration du tag divergent sur les besoins argon2.

## Exploitation

- Token utilisateur dans `~/.config/talk-openbao/token`, jamais dans `~/.vault-token` ou un fichier de production.
- Sauvegardes PVC quotidiennes sans chiffrement acceptées comme déviation : copies hors nœud à accès restreint, secrets d'unseal séparés et restauration testée. Le risque de lecture des copies est documenté.
- Nettoyage de l'accès de reconnaissance terminé ; namespace `talk-openbao` conservé pour la phase 1.
