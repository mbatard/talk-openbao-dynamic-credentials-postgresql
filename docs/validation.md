# Journal de validation — version publique

> Version assainie. Les résultats détaillés opérationnels restent dans le journal privé. Aucun identifiant, token ou secret n'est inclus.

## Phase 0 — terminée

**Validation de l'auteur obtenue le 20 décembre 2026.** L'inventaire, les versions, l'architecture, le budget et les déviations ont été acceptés.

### Critères satisfaits

- [x] Dépôt local et conventions Git inventoriés, puis dépôt initialisé et intégré à `origin/main`.
- [x] Contexte et capacités du cluster relevés en lecture seule avec un compte dédié.
- [x] Versions Talos, Cilium, Argo CD et Traefik relevées ; resources et espace disque mesurés.
- [x] Flux DNS/TLS identifiés et testés : split DNS interne valide et HTTP 404 attendue avant déploiement depuis le pod et le poste client.
- [x] Autorisations du compte de reconnaissance testées : lectures nécessaires autorisées, Secrets/ConfigMaps/écritures/`watch`/`exec`/`port-forward` refusés.
- [x] Mode de déploiement choisi : **Helm manuel**, Argo CD volontairement arrêté.
- [x] Versions choisies et inspectées : OpenBao v2.7.4/chart 0.30.9, Helm v3.22.2, PostgreSQL 18.7, Authelia chart 0.11.23/app 4.39.24 et CLI bao v2.7.4 ; images AMD64 vérifiées.
- [x] Clients inventoriés : macOS, DBeaver CE 26.3.0 et plugin build 1.0.0.202612110155 ; plugins Premium Minds aussi utilisés en entreprise pour DBeaver et IntelliJ. IntelliJ reporté faute de licence de test.
- [x] IdP choisi : Authelia sur `<NODE_IDP>`, Microsoft Entra exclu et `userpass` en secours.
- [x] Noms, ports, ressources, certificats, chemin du token, sauvegarde et limites documentés.

### Preuves techniques réalisées

- Chart OpenBao 0.30.9 : `helm show chart`, `helm show values` et `helm lint` réussis.
- Images OpenBao `2.7.4`, PostgreSQL `18.7-trixie` et Authelia `4.39.24` : manifestes AMD64 vérifiés.
- Helm v3.22.2 installé sur sandbox et poste admin avec contrôle SHA-256.
- Espace `/opt` mesuré sur les deux nœuds candidats et jugé largement suffisant pour 4 Gi.
- Split DNS Unbound : les deux noms de démonstration résolvent en `<PROXY_INTERNAL_IP>` depuis le pod PHP.
- HTTP 404 obtenu depuis le pod et le poste client pour les deux URLs, confirmant DNS, TLS et routage avant déploiement.
- ACL et `use_backend` présentes ; `haproxy -c` ne signale aucune erreur.
- Wildcard Let's Encrypt avec SAN couvrant les deux noms et renouvellement acme.sh quotidien avec déploiement PEM et reload confirmés.

### Déviations acceptées

1. **HTTP restreint interne** après terminaison TLS chez le reverse proxy, avec firewall, Cilium deny-by-default, allowlist, rate limiting, audits et tests de non-régression obligatoires.
2. **Chart Authelia 0.11.23** : `--skip-schema-validation` accepté pour le template, mais `helm lint` échoue sur l'issue #447. Revue manuelle et server dry-run obligatoires.
3. **PostgreSQL SCRAM sans TLS interne** : nouvelle déviation acceptée pour le réseau administré, avec NetworkPolicies et `sslmode=prefer` côté OpenBao. Retour au certificat interne si les contrôles échouent.
4. **Sauvegardes PVC sans chiffrement** : copies hors nœud à accès restreint, secrets d'unseal séparés et restauration testée. Risque de lecture des copies documenté.
5. **Stockage local mono-nœud** : pas de HA, affinity et perte possible d'un nœud ; restauration hors cluster obligatoire.
6. **IntelliJ non validé** : preuves initiales DBeaver uniquement, sans modification de l'abstract sans accord.

## Nettoyage de la reconnaissance — terminé

- ServiceAccount, ClusterRoleBinding et ClusterRole supprimés puis vérifiés `NotFound`.
- Kubeconfig distant et local supprimés.
- Règles réseau temporaires `22`, `16443` et `6443` retirées ; contrôle final sans correspondance.
- Namespace `talk-openbao` conservé, aucun PVC ou autre namespace supprimé.

## Travaux restant en phase 1

- Revue des values et server dry-run avant chaque application.
- Création d'une identité de déploiement limitée aux namespaces.
- Installation/test du CLI `bao` et mesure du login Authelia.
- Implémentation des contrôles publics et tests de non-régression.
- Test de restauration hors cluster et test réel du plugin DBeaver avec OpenBao.
