# HAProxy OIDC — proposition de correction du back-channel

> Version publique assainie du 20 décembre 2026. **Les routes sont désactivées jusqu'à correction. Ne pas appliquer cette proposition sans revue et accord explicite.** Les valeurs entre `<...>` sont des placeholders à adapter et les sorties `haproxy -c` et curl seront consignées avant toute réactivation.

## Principe

Conserver deux catégories de sources distinctes :

- `network_allowed` pour les utilisateurs autorisés à accéder aux interfaces OIDC ;
- `srv_talos_1`, `srv_talos_2`, `srv_talos_3` pour le back-channel OpenBao → Authelia depuis les nœuds du cluster.

Ne pas désactiver `backend_talos`, qui sert aussi les autres sites. Ne commenter que les lignes `use_backend` propres à `authelia_example` et `openbao_example` pendant la correction.

## Lignes candidates à revue

### Accès utilisateur, à réactiver seulement après validation de l'ACL back-channel

```text
use_backend backend_talos if authelia_example network_allowed
use_backend backend_talos if openbao_example network_allowed
```

### Back-channel Talos, à ajouter avant tout test OIDC

```text
use_backend backend_talos if authelia_example srv_talos_1
use_backend backend_talos if authelia_example srv_talos_2
use_backend backend_talos if authelia_example srv_talos_3
use_backend backend_talos if openbao_example srv_talos_1
use_backend backend_talos if openbao_example srv_talos_2
use_backend backend_talos if openbao_example srv_talos_3
```

Ces lignes supposent que le traffic des pods arrive à HAProxy avec l'IP du nœud, comportement courant avec le masquerade Cilium. **Vérifier l'IP source réelle dans les logs HAProxy.** Si elle appartient à `<POD_CIDR>` au lieu des IP des nœuds, ne pas ouvrir ce CIDR par défaut : documenter la source et faire valider une ACL plus précise avec les NetworkPolicies Cilium.

## Validation avant réactivation

1. Relire le diff et sauvegarder `/etc/haproxy/haproxy.cfg`.
2. Exécuter `sudo haproxy -c -f /etc/haproxy/haproxy.cfg` et ne recharger que si la configuration est valide.
3. Depuis une IP de `network_allowed`, vérifier que `openbao.example.com` et `authelia.example.com` répondent comme prévu avant déploiement des backends.
4. Depuis une IP hors `network_allowed` et hors nœuds Talos, vérifier le refus.
5. Depuis le pod PHP, vérifier la résolution `<PROXY_INTERNAL_IP>` et le flux HTTPS vers les deux noms. Une réponse HTTP, même 404 avant déploiement, valide le back-channel ; un 403 impose d'inspecter l'IP source et l'ACL.
6. Contrôler les logs HAProxy pour confirmer les IP source et l'absence d'accès admin non prévu.

## Contrôles publics restant à implémenter en phase 6

- Allowlist des chemins UI/OIDC/credentials et refus des routes d'administration, configuration, roles et rotation.
- Client OIDC confidentiel avec secret hors Git et PKCE S256 ; callbacks exacts UI et CLI.
- Tokens utilisateur courts non privilégiés, rate limiting Authelia, trusted proxies explicites et audits sans secrets.
- HSTS spécifique aux deux hôtes après stabilisation, revue du timeout client de 90 s et de `option httpclose` pour le parcours de login.
- PostgreSQL et administration jamais publics ; procédure de révocation et plan de secours testés.
