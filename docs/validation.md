# Journal de validation du POC — version publique

> Version assainie. Les résultats opérationnels détaillés restent privés. Aucun identifiant, token ou secret n'est inclus. La référence de périmètre est `docs/poc-plan.md`.

## Décision de recentrage — validée

Le 20 décembre 2026, l'auteur a validé un **POC minimal pour valider le talk avant les CFP Devoxx et Cloud Native Days France** :

- OpenBao/PostgreSQL sur `<NODE_APP>`, `userpass`, port-forward local uniquement ;
- pas de sauvegarde, pas d'Authelia/OIDC ni de routes publiques ;
- pas de TLS dans les pods ni de cert-manager ;
- Cilium minimal et audit différé ;
- mise à jour de cette PR pour aligner la publication.

Les choix de phase 0 restent historiques. Les anciennes déviations Authelia, HAProxy et sauvegarde ne s'appliquent plus à ce POC.

## Résultats locaux réellement obtenus

### PostgreSQL jetable

Test réussi avec Docker 29.10.2 et le tag exact `postgres:18.7-trixie`, en UID 999, capacités retirées et limite mémoire demandée de 256 MiB :

- initialisation unique, absence de `trust` et stockage des mots de passe en SCRAM ;
- connexions et droits RO/RW, refus d'écriture du rôle RO ;
- `bao_manager` limité à `CREATEROLE`, sans lecture métier, création de superuser ou accord de `mission_owner` ;
- expiration `VALID UNTIL`, révocation des rôles et rotation du mot de passe du manager avec refus de l'ancien ;
- privilèges par défaut des futurs objets `mission_owner`.

Corrections validées par ce test : fichiers auxiliaires `.inc` pour éviter une double exécution, `ON_ERROR_STOP=1`, mot de passe temporaire hexadécimal non ambigu et appartenances du manager en `INHERIT FALSE, SET FALSE`.

**Limite :** le Docker local est ARM64. Ce test ne valide pas l'exécution AMD64 du cluster ; les digests AMD64 ont été vérifiés séparément. Les conteneurs ont été supprimés et aucun secret n'a été affiché.

Le code de l'entrypoint officiel a été vérifié : dans cette image, un `.sh` exécutable est lancé en processus fils et un `.sh` non exécutable est sourcé. Le StatefulSet monte donc `00-init.sh` en `0644`. Le test final complet a réussi dans ce mode et confirme que `MANAGER_PASSWORD` et `PGOPTIONS` sont absents de l'environnement de PID 1 après `unset`, sans afficher leurs valeurs.

### Rendus et statiques

- `helm lint` et `helm template` OpenBao réussis avec Helm v3.22.2 après simplification.
- Lint/template du chart YAML temporaire PostgreSQL+Cilium+RBAC réussis. Commande reproductible, sans accès au cluster :

  ```bash
  bash demo/scripts/lint-poc-manifests.sh
  ```
- Rendu OpenBao : ServiceAccount sans automount, ConfigMap, trois Services ClusterIP, StatefulSet avec un seul PVC data et hook de test non exécuté.
- Aucun ClusterRole, ClusterRoleBinding, webhook, NodePort/LoadBalancer, PVC audit ou motif `skip-verify`/`SKIP_VERIFY` dans ce rendu.
- Scripts externes et ConfigMap identiques après normalisation des fins de fichier ; `git diff --check` et `bash -n` réussis.
- Documentation Cilium v1.20.5 vérifiée : les règles vides du default-deny n'autorisent aucun flux.
- CLI `bao` v2.7.4 installé localement après vérification SHA-256 de l'archive officielle Linux ARM64. Installateur reproductible `demo/scripts/install-bao-sandbox.sh`, sans écrasement ; aucune commande CLI envoyée au cluster à ce stade.

## État du cluster et portes restantes

- Aucun workload n'existait au début du recentrage ; OpenBao a ensuite été installé avec accord, sans PostgreSQL ni Authelia.
- **Préflight du nouveau `talk-deployer` réussi :** fichier en `0600`, répertoire en `0700`, contexte/namespace conformes, API v1.37.4, HTTPS avec CA et `insecure-skip-tls-verify` désactivé. Token à durée limitée valide au moment du contrôle, sans afficher sa valeur ni son expiration publique. Autorisations minimales et refus hors namespace confirmés.
- **Trois server dry-runs révisés réussis sans avertissement :** quatre CiliumNetworkPolicies ; ressources OpenBao complètes avec le hook de test ; ConfigMap, Service et StatefulSet PostgreSQL. Chaque `apply` portait `--dry-run=server --validate=true`.
- **Non-persistence des dry-runs vérifiée :** 20 ressources cibles contrôlées après les dry-runs étaient toujours `NotFound`, y compris PVC, Secret bootstrap et Secret de release Helm. Aucun pod, StatefulSet, Service ou PVC n'existait alors dans `talk-openbao`.
- **Application Cilium réelle approuvée et réalisée :** après un nouveau dry-run, les quatre policies ont été créées à `20:34:49Z` avec `talk-deployer`. Lecture API conforme et toujours aucun workload dans le namespace. La mise en application réseau et `fromEntities: host` restent à tester avec les futurs pods/port-forward.
- **Installation OpenBao approuvée et réalisée :** release Helm révision 1 déployée à `20:40:20Z`, chart `0.30.9` et application `v2.7.4`. ServiceAccount sans automount, ConfigMap, trois Services ClusterIP, StatefulSet mono-replica, pod et PVC data `1Gi` créés ; hook de test absent.
- **Contrôles OpenBao :** pod Running sur `<NODE_APP>`, PVC Bound, image par digest, `restartCount: 0`. Santé via port-forward : `initialized: false`, `sealed: true`, readiness HTTP `501` et liveness HTTP `204`. Le flux Cilium `fromEntities: host` fonctionne pour ce port-forward. L'affinité directe du PV n'a pas été lue avec l'identité namespacée.
- **Initialisation/unseal approuvés et réussis :** seconde revue sans bloqueur puis nouvel accord explicite 1 part/seuil 1. Santé HTTP 200, pod **Ready** et zéro redémarrage. Réponse sensible conservée dans `.opencode-secrets/openbao-init.json` en `0600`, répertoire `0700`, structure validée sans affichage et fichier ignoré par Git.
- **Opérateur créé avec accord final :** troisième revue sans bloqueur puis création de `poc-operator`. `bao token lookup` confirme uniquement `default` et `poc-operator`, `creation_ttl: 7200`, `explicit_max_ttl: 14400`, `ttl: 7199`, `renewable: true`. Token dans `.opencode-secrets/openbao-operator.token` en `0600`, ignoré par Git, aucune quarantaine. Aucun montage, utilisateur ou rôle database créé à cette étape.
- **Phase root approuvée et réussie :** `database` et `userpass` activés, policies mission écrites et `poc-operator` mis à jour avec `list config/roles`. Tests opérateur réels : `database/config` et `database/roles` vides retournent statut 2 avec `{}` et stderr vide en v2.7.4. Aucune quarantaine, aucun utilisateur/crédential et deux pods Ready sans redémarrage.
- **Second renouvellement et Secret PostgreSQL validés :** nouveau kubeconfig en `0600`, HTTPS/CA et RBAC conformes. `postgresql-bootstrap` a passé le server dry-run puis a été créé en type `Opaque` avec exactement `postgres-password` et `manager-password`, deux valeurs aléatoires indépendantes de 64 caractères hexadécimaux. Valeurs jamais affichées ni passées en arguments ; fichiers temporaires supprimés.
- **Cause et reprise PostgreSQL :** les valeurs initiales contenaient un saut de ligne final, provoquant un échec SCRAM dans l'entrypoint avant les scripts métier. Après logs admin assainis, reprise approuvée sans changement RBAC : `replicas: 0` par apply, suppression du seul PVC en échec et de l'ancien Secret, nouveau Secret de 64 octets sans newline, puis `replicas: 1`. Pod Ready sur `<NODE_APP>`, PVC Bound et `restartCount: 0`.
- **Validation SQL AMD64 en lecture seule :** SCRAM, attributs et appartenances du manager, propriétaire de la table, trois lignes fictives, privilèges RO/RW, refus INSERT RO, lecture RO par `SET ROLE`, refus de lecture métier du manager et `SHOW ssl = off`. Aucune création de rôle ou écriture pendant ces contrôles.
- **Configuration database approuvée et réussie :** `postgresql-demo` et les trois rôles sont écrits et relus avec le plugin PostgreSQL, `bao_manager`, les `allowed_roles` exacts et les TTL 3600/3600 puis 30/60. Connexion en `sslmode=prefer`, SCRAM et statements de rotation configurés sans afficher le secret. Aucune credential générée et aucune rotation.
- **Test readonly approuvé et validé :** credential généré avec `poc-operator`, login SCRAM correspondant, trois lignes lues, INSERT refusé et `SHOW ssl = off`. Lease révoqué avec `bao lease revoke -sync`. Après correction du client de vérification, le comptage confirme **0 rôle dynamique** et l'ancien login est refusé avec statut 2. Quarantaine supprimée après preuve, aucun rôle dynamique actif restant.
- **Test readwrite et unicité validés :** deux credentials du même rôle ont des noms et mots de passe distincts. Logins SCRAM A/B, INSERT/UPDATE/SELECT puis ROLLBACK sans persistance, deux leases révoqués, deux rôles supprimés et deux anciens logins refusés. Contrôle indépendant : trois lignes intactes, aucune ligne de test et aucun rôle readwrite résiduel.
- **Expiration naturelle 30 s validée :** credential `mission-impossible` avec `lease_duration: 30`, login initial et trois lignes. `rolvaliduntil` restant mesuré à **33.2 s** au premier contrôle, cohérent avec la marge de 5 s et le temps écoulé. Sans `lease revoke`, premier refus de nouveau login et suppression du rôle mesurés à **30 s**. Aucun rôle dynamique résiduel, trois lignes intactes et temporaires supprimés.
- **Série complète 5 s validée :** après renouvellement des tokens, 10 essais avec login initial et expiration naturelle sans révocation manuelle. Premiers refus **5303–5976 ms** (moyenne 5478,3 ms), suppressions **5485–5902 ms** (moyenne 5697,4 ms), `rolvaliduntil` initial **8.0–9.1 s** (moyenne 8.65 s). Aucun rôle résiduel. Tableau et limites dans `docs/ttl-5s-results.md` : cela ne prouve pas exactement 5,000 s et les polls indépendants ne prouvent pas l'ordre fin refus/suppression. Aucun titre modifié.
- **Rotation du manager validée :** après correction d'un statement personnalisé invalide, `root_rotation_statements: []` utilise le défaut du plugin. Ancien manager refusé, readonly généré/testé/révoqué, rôle supprimé et configuration sans `password`.
- **Runtime sans secrets bootstrap validé :** nouvel pod Ready avec `restartCount: 0`, même PVC/volume et OpenBao inchangé. Environnement limité à `PGDATA` et `POSTGRES_INITDB_ARGS`. Administration SQL intacte, ancien manager refusé et génération/test/révocation readonly réussie après redémarrage. Secret Kubernetes conservé pour administration/récupération.
- **Utilisateurs créés et logins de test révoqués :** `demo-ro` avec `token_policies: ["mission-ro"]`, `demo-rw` avec `["mission-impossible", "mission-rw"]`, `token_ttl: 3600`, `token_explicit_max_ttl: 14400` et `password_present: false`. Logins `-no-print`, lookups filtrés sans `id`/accessor, `revoke-self` et contrôles post-révocation réussis. Password files en `0600` dans `.opencode-secrets` (`0700`), ignorés par Git, aucun temporaire/quarantaine et pods Ready sans redémarrage.
- **Test DBeaver et cache validés fonctionnellement :** readonly avec `mission_demo`, trois lignes et INSERT refusé ; readwrite avec SELECT=1 puis zéro ligne après ROLLBACK. Après renouvellement du token utilisateur expiré, la séquence `mission-impossible` montre une erreur d'accès à 5 s puis une reconnexion avec un suffixe d'identifiant différent. Cela démontre fonctionnellement le renouvellement du credential dynamique après expiration. Résultats détaillés dans `docs/dbeaver-results.md`, sans identifiants ni suffixes publiés.
- Restent : confirmation de fermeture des tunnels, vérification finale des rôles avec tokens sandbox renouvelés si nécessaire, tests de refus serveur approuvés, décision sur le titre « cinq secondes » et nettoyage final approuvé du Secret bootstrap, des password files, des tokens utilisateur et des kubeconfigs/tokens. Ne pas relancer le script d'initialisation OpenBao ; reprise après coupure manuelle.

## Phase 0 — historique terminé

L'inventaire, les versions, l'architecture initiale, le budget et les déviations avaient été acceptés. L'accès de reconnaissance a été supprimé et vérifié `NotFound`, les kubeconfigs supprimés et le namespace `talk-openbao` conservé. Argo CD reste volontairement arrêté et Helm manuel est retenu.
