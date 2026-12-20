# Synthèse publique de la phase 0

> Version assainie pour publication. Les valeurs entre `<...>` sont des placeholders à adapter. Aucun identifiant, token, kubeconfig ou secret n'est inclus.

## Environnement

- Trois nœuds AMD64 Ready sous Talos v1.14.8 et Kubernetes v1.37.4.
- Cilium v1.20.5, Traefik v3.7.5, Metrics Server v0.9.1 et local-path v0.0.35.
- Argo CD est volontairement arrêté pour consommation excessive et instabilité : **Helm manuel est retenu**, sans réactivation sur ce cluster.
- cert-manager n'est pas installé et n'est pas nécessaire dans l'architecture retenue.
- L'espace disque disponible a été mesuré sur les deux nœuds candidats et est largement supérieur aux 4 Gi proposés.

## Choix techniques

| Sujet | Choix |
|---|---|
| OpenBao | Application v2.7.4, image `quay.io/openbao/openbao:2.7.4`, chart 0.30.9 |
| PostgreSQL | 18.7, image `postgres:18.7-trixie`, manifeste AMD64 vérifié |
| Authelia | Chart 0.11.23 + application 4.39.24, image `ghcr.io/authelia/authelia:4.39.24` |
| Helm | v3.22.2 sur le sandbox et le poste admin, checksum vérifié |
| CLI | `bao` v2.7.4 choisi, installation et tests en phase 1 |
| Placement | OpenBao/PostgreSQL sur `<NODE_APP>`, Authelia dédiée sur `<NODE_IDP>` |
| Namespaces | `talk-openbao` et `talk-authelia` |
| Client initial | DBeaver CE 26.3.0 sur macOS, plugin Premium Minds build 1.0.0.202612110155 ; IntelliJ reporté |

Enveloppe proposée : **450m/512Mi requests, 1 CPU/1 Gi limits et 4 Gi de PVC**. OpenBao/PostgreSQL utilisent 200m/256Mi requests et 500m/512Mi limits avec 3 Gi ; Authelia utilise 250m/256Mi requests et 500m/512Mi limits avec 1 Gi, à ajuster après un login réel. Ces valeurs sont prévues pour un lab surveillé, pas pour la production.

## Réseau et certificats

- DNS publics de démonstration : `openbao.example.com` et `authelia.example.com`.
- Frontend HTTPS mutualisé sur 443 conservé ; terminaison TLS chez le reverse proxy puis HTTP restreint sur un réseau administré.
- Split DNS fourni par un serveur Unbound dédié : les noms résolvent en `<PROXY_INTERNAL_IP>` depuis le pod de test. Le back-channel OpenBao → Authelia passe par le reverse proxy en hairpin.
- Tests réalisés : résolution interne validée et HTTP 404 depuis le pod et le poste client, réponse attendue avant déploiement. La configuration HAProxy est valide et les routes sont présentes.
- Callbacks documentés pour OpenBao v2.7.x :
  - UI : `https://openbao.example.com/ui/vault/auth/oidc/oidc/callback` ;
  - CLI : `http://localhost:8250/oidc/callback` ;
  - direct : `https://openbao.example.com/v1/auth/oidc/oidc/callback`.
- Wildcard Let's Encrypt avec SAN couvrant les deux noms, renouvelé chaque jour par acme.sh **hors cluster**, avec déploiement du PEM et reload du proxy. Aucun identifiant DNS dans les pods.

## Déviations acceptées et contrôles

1. **HTTP restreint interne** : compensé par firewall, Cilium deny-by-default, allowlist de chemins, rate limiting, audits et tests de non-régression. Retour au re-chiffrement ou à VPN si les contrôles échouent.
2. **Chart Authelia 0.11.23** : issue #447 sur les `$ref` externes. `--skip-schema-validation` est accepté pour le template, mais `helm lint` échoue ; revue manuelle et server dry-run obligatoires.
3. **Stockage local mono-nœud** : pas de HA. Sauvegardes hors nœud et restauration testée obligatoires.
4. **Sauvegardes PVC sans chiffrement** : déviation acceptée avec copies hors nœud à accès restreint et secrets d'unseal séparés. Le risque de lecture des copies non chiffrées est documenté.
5. **IntelliJ non validé** : preuves initiales limitées à DBeaver ; README/abstract ne seront modifiés qu'avec accord.

Contrôles publics requis : client OIDC confidentiel avec PKCE S256, tokens utilisateur courts non privilégiés, refus des routes d'administration, PostgreSQL et administration privés, audits sans secrets et révocation testée.

## Exploitation et nettoyage

- Token utilisateur : `~/.config/talk-openbao/token` en `0600`, répertoire `0700` ; équivalent Windows `%LOCALAPPDATA%\talk-openbao\token` avec ACL utilisateur. Ne pas réutiliser `~/.vault-token`.
- Sauvegardes hors cluster avec enveloppe séparée pour les clés d'unseal et restauration testée.
- L'accès temporaire de reconnaissance a été supprimé : RBAC vérifié `NotFound`, kubeconfig supprimés et règle réseau temporaire retirée. Le namespace `talk-openbao` est conservé.

## Suite en phase 1

- Revue des values et server dry-run avant chaque application.
- Identité de déploiement limitée aux namespaces, sans cluster-admin pour les scripts courants.
- Installation/test du CLI `bao`, mesure du login Authelia et ajustement mémoire si nécessaire.
- Implémentation des firewall, NetworkPolicies, allowlist, rate limiting et audits.
- Test de restauration et test réel du plugin DBeaver avec OpenBao.

Documents associés : `PLAN_TECHNIQUE_TALK_OPENBAO.md`, `docs/phase-1-plan.md` et exemples dans `demo/`.
