# Plan proposé pour la phase 1 — infrastructure minimale isolée

> Document de travail du 20 décembre 2026. **Aucune modification du cluster ne sera faite avant validation explicite de chaque étape.** La phase 0 et le nettoyage de la reconnaissance sont terminés.
> **Version publique assainie :** les valeurs entre `<...>` sont des placeholders à adapter ; ne pas exécuter les commandes telles quelles.

## État de départ

- Namespace `talk-openbao` conservé, sans workload ni PVC.
- Accès de reconnaissance supprimé ; token expiré et kubeconfig supprimés.
- Git initialisé et intégré à `origin/main` ; historique privé conservé localement. La présente branche `public-docs` contient uniquement des fichiers assainis et ne doit pas être confondue avec l'historique privé.
- Helm v3.22.2 disponible sur le sandbox et sur le poste admin dans `/usr/local/bin/helm-v3.22.2`.
- Espace disque mesuré sur `<NODE_IDP>` et `<NODE_APP>`, largement suffisant pour l'enveloppe proposée.

## Décisions et points de validation restants

- **Plan et listener OpenBao HTTP interne validés** : HTTPS public obligatoire et `BAO_SKIP_VERIFY` interdit.
- **PostgreSQL : SCRAM sans TLS interne accepté comme nouvelle déviation.** Configuration candidate : `pg_hba.conf` en `host` avec SCRAM et URL OpenBao en `sslmode=prefer` pour permettre une migration TLS ultérieure. PostgreSQL reste non public ; retour au certificat interne si les contrôles réseau échouent.
- **Routes Authelia/OpenBao : désactivation confirmée par l'auteur.** Une **ACL Talos dédiée** est retenue pour le back-channel. Ne réactiver qu'après validation de `haproxy -c`, d'un accès utilisateur autorisé, d'un refus non autorisé et du flux pod OpenBao → Authelia ; le port-forward privé reste préférable pour le POC.
- **Premier commit Git :** OpenCode autorisé à le créer après présentation du diff, sans remote ni push.
- **Sauvegardes : déviation sans chiffrement acceptée par l'auteur** pour le script PVC quotidien. Conditions déclarées à vérifier : copies hors nœud à accès restreint, clés d'unseal/secrets dans une enveloppe séparée et test de restauration. **Risque résiduel documenté :** toute personne accédant aux copies pourra lire les données et secrets qu'elles contiennent. Avant l'initialisation OpenBao, confirmer la destination hors nœud et l'enveloppe des clés ; avant la phase 2, prouver une restauration.
- **Identité de déploiement :** règles RBAC dérivées des manifests rendus, sans cluster-admin ni wildcard injustifié.

## Étape 1A — OpenBao seul

### Fichiers proposés

- `demo/kubernetes/openbao/values.yaml` ;
- `demo/kubernetes/openbao/README.md` pour les valeurs et écarts ;
- `demo/kubernetes/access/deploy-rbac.yaml` après revue du rendu ;
- `docs/runbook.md` pour les commandes exactes et la procédure unseal.

### Values candidates à revue

- chart `0.30.9`, application et image `2.7.4` ; digest AMD64 documenté ;
- standalone PebbleDB mono-replica, `server.ha.enabled: false`, dev mode désactivé ;
- `server.image.tag: 2.7.4` ;
- `server.nodeSelector.kubernetes.io/hostname: <NODE_APP>` ;
- requests `100m/128Mi`, limits `250m/256Mi` ;
- `server.dataStorage`: `1Gi`, `local-path`, retention à revue pour éviter une suppression accidentelle ;
- `server.auditStorage`: `1Gi`, `local-path`, si l’audit fichier est retenu ;
- injector, CSI, snapshot agent, authDelegator et serviceDiscovery désactivés ;
- UI en `ClusterIP` uniquement, pas de LoadBalancer/NodePort/Ingress créé par le chart ;
- NetworkPolicies dédiées plutôt que la politique large du chart.

**Point de déviation à confirmer dans les values :** le choix validé « terminaison proxy + HTTP restreint » permet un listener OpenBao HTTP uniquement sur les flux internes autorisés. Les clients publics utiliseront exclusivement `https://openbao.example.com` avec CA publique vérifiée ; `BAO_SKIP_VERIFY` reste interdit. Si l'auteur veut rétablir le TLS dans le pod, il faudra ajouter un certificat et revoir cette déviation avant d'écrire les values.

### Déploiement et validations

1. Produire `helm template` et `helm lint` avec Helm v3.22.2 ; relire les ressources cluster-scoped, les Secrets et les images.
2. Créer les règles RBAC minimales dérivées de ce rendu, puis un token de déploiement à durée limitée dans un kubeconfig privé. Ne pas réutiliser l’ancien compte de reconnaissance.
3. Appliquer labels, quotas/limites et NetworkPolicies dédiées après accord séparé.
4. Installer le chart après accord séparé, vérifier PVC sur <NODE_APP>, probes, Service ClusterIP et absence de ClusterRole/Webhook inattendu.
5. Initialiser une seule fois hors Git/log : clés d’unseal et token root dans une enveloppe chiffrée séparée, puis créer un token opérateur dédié.
6. Configurer l’audit sans raw logging, avec rotation/limitation documentée. Contrôler `bao status`, `/v1/sys/health` et l’accès HTTPS public avec CA valide.
7. Tester un redémarrage du seul pod OpenBao après accord explicite, avec unseal documenté et sans toucher aux autres workloads.

**Critères de sortie 1A :** pod prêt et unsealed, PVC persistant sur <NODE_APP>, UI/API accessibles uniquement par les canaux approuvés, aucun secret dans Git/logs, ressources dans l’enveloppe et procédure de reprise prouvée.

## Étape 1B — PostgreSQL seul, après validation 1A

### Fichiers proposés

- `demo/kubernetes/postgresql/statefulset.yaml` ;
- `demo/kubernetes/postgresql/service.yaml` ;
- `demo/kubernetes/postgresql/configmap.yaml` ;
- `demo/postgresql/init/` pour la phase 2, pas pour ce déploiement initial ;
- un `SealedSecret` généré localement pour le bootstrap, versionné uniquement sous forme chiffrée après revue, jamais le secret en clair.

### Décision retenue : SCRAM sans TLS interne, déviation documentée

L'auteur accepte SCRAM sans TLS uniquement sur le réseau administré. Configuration candidate : `pg_hba.conf` en `host` avec SCRAM, sans `trust`, et URL OpenBao en `sslmode=prefer` pour permettre une migration TLS ultérieure. **Le flux interne sera effectivement non chiffré** et devra être limité par NetworkPolicies ; PostgreSQL ne sera jamais publié. Si l'isolation ou les contrôles échouent, retour obligatoire à un certificat interne émis hors cluster avec `sslmode=verify-full`.

### Déploiement et validations

1. Vérifier le contrôleur Sealed Secrets et la version de `kubeseal` avant de chiffrer le bootstrap.
2. Déployer un StatefulSet mono-replica `postgres:18.7-trixie`, PVC `1Gi` sur <NODE_APP>, requests `100m/128Mi`, limits `250m/256Mi`, Service ClusterIP uniquement.
3. Configurer SCRAM, `pg_hba.conf` sans `trust`, logs sans mots de passe et TLS selon la décision ci-dessus.
4. Tester readiness, DNS, connexion administrateur et connexion OpenBao → PostgreSQL sur le canal retenu. Le port PostgreSQL ne sera jamais publié.
5. Effectuer une sauvegarde hors cluster selon le mécanisme de protection validé, puis une restauration de test avant de passer à la phase 2.

**Critères de sortie 1B :** base dédiée prête, SCRAM et canal TLS/déviation validés, PVC sur <NODE_APP>, aucun accès public, restauration hors cluster prouvée.

## Étape 1C — POC Authelia privé, après 1A/1B

### Conditions préalables

Les routes `authelia.example.com` et `openbao.example.com` sont **désactivées jusqu'à correction**, à la demande de l'auteur. La correction retenue est une **ACL Talos dédiée** pour le back-channel, distincte de `network_allowed` pour les utilisateurs. Avant tout POC public, valider `haproxy -c`, l'accès utilisateur autorisé, le refus non autorisé et le flux pod OpenBao → Authelia. Le `port-forward` privé reste préférable pour les tests techniques. Les routes ne seront ouvertes à d'autres sources qu'en phase 6, après allowlist de chemins, PKCE S256, client confidentiel, rate limiting et audits.

### Fichiers proposés

- `demo/kubernetes/authelia/values.yaml` ;
- `demo/kubernetes/authelia/README.md` pour la déviation de schéma ;
- `docs/authelia.md` pour configuration, secrets et mesure mémoire.

### Values candidates à revue

- chart `0.11.23`, application `4.39.24`, image `ghcr.io/authelia/authelia:4.39.24` ;
- `pod.kind: Deployment`, `pod.replicas: 1`, stratégie `Recreate` pour SQLite RWO ;
- nodeSelector `kubernetes.io/hostname: <NODE_IDP>` ;
- requests `250m/256Mi`, limits `500m/512Mi` à ajuster après mesure ;
- `pod.enableServiceLinks: false` ;
- `persistence.enabled: true`, `persistence.size: 1Gi`, `persistence.storageClass: local-path` ;
- Service ClusterIP, Ingress désactivé et OIDC désactivé pendant le POC privé ;
- `configMap.authentication_backend.file.enabled: true` avec identités fictives dans un `existingSecret` ;
- `configMap.storage.local.enabled: true` avec `/config/db.sqlite3` ;
- `configMap.notifier.filesystem.enabled: true` avec `/config/notification.txt` ;
- cookies limités à `authelia.example.com`, URL Authelia et redirection à valider dans la documentation du tag ;
- `existingSecret` pour session, stockage, HMAC, utilisateurs et futur secret OIDC, plutôt que le Secret généré par défaut.

### Déploiement et validations

1. Revoir manuellement toutes les values, puis exécuter `helm template --skip-schema-validation` et un **server dry-run obligatoire**, car `helm lint` échoue sur l’issue #447.
2. Déployer uniquement après accord, vérifier Deployment mono-replica, PVC sur <NODE_IDP>, Service ClusterIP et absence d’exposition publique.
3. Tester un login fictif par `port-forward`, mesurer la mémoire réelle et ajuster les limits. La documentation du tag est contradictoire : FAQ 1 Go contre configuration argon2 `65536` KiB (64 MiB).
4. N’activer OIDC et les routes publiques qu’en phase 6, après allowlist de chemins, PKCE S256, client confidentiel, rate limiting, trusted proxies et audits.

**Critères de sortie 1C :** login fictif privé réussi, mémoire mesurée et ajustée, SQLite persistant sur <NODE_IDP>, aucun accès public tant que les contrôles ne sont pas en place.

## Contrôles transverses avant chaque application

- Contexte admin explicitement vérifié et namespace attendu.
- Revue du diff Git et scan de secrets ; aucun mot de passe dans les arguments, les logs ou les captures.
- `helm template`/`lint` lorsque supporté, validation YAML et server dry-run.
- Vérification des images et digests AMD64, des requests/limits et des PVC.
- NetworkPolicies deny-by-default, DNS et seuls flux approuvés.
- Sauvegarde hors cluster selon la déviation sans chiffrement acceptée : accès restreint, clés d'unseal/secrets séparés et restauration testée. Risque de lecture des copies non chiffrées documenté.
- Confirmation explicite pour tout `apply`, `delete`, redémarrage, test de panne ou changement HAProxy/CoreDNS.

## Commandes de préflight en lecture seule proposées

```bash
git status --short --branch
helm version --short
ssh admin@<ADMIN_HOST> '/usr/local/bin/helm-v3.22.2 version --short'
ssh admin@<ADMIN_HOST> 'kubectl config current-context'
ssh admin@<ADMIN_HOST> 'kubectl --context admin@<CLUSTER_CONTEXT> get pods,services,pvc,networkpolicy -n talk-openbao'
ssh admin@<ADMIN_HOST> 'kubectl --context admin@<CLUSTER_CONTEXT> get crd ingressroutes.traefik.io -o jsonpath="{.spec.versions[*].name}"'
ssh admin@<ADMIN_HOST> 'talosctl mounts -n <NODE_2>,<NODE_3>'
```

Les commandes `apply`, `delete`, `create token`, redémarrages et changements proxy seront soumises séparément à validation avec leurs manifests et leur périmètre exact.
