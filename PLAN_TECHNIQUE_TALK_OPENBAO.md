# Plan technique du talk OpenBao + PostgreSQL

> Cahier des charges et feuille de route à importer dans OpenCode.
> Auteur du talk : Mikael Batard. Document de travail, à compléter avec les résultats réels des tests.
> **Version publique assainie :** les valeurs entre `<...>` sont des placeholders à adapter à votre environnement ; ne pas les utiliser tels quels dans des commandes.

## 1. Contexte et objectif de la mission

- Dépôt cible : https://github.com/mbatard/talk-openbao-dynamic-credentials-postgresql
- Titre envisagé : **Ce mot de passe s'autodétruira dans cinq secondes. Bonne chance.**
- Format : 45 minutes, en français, talk technique + démos live + REX, niveau intermédiaire.
- Technologies : OpenBao (et non HashiCorp Vault pour la démo), PostgreSQL, CLI `bao`, DBeaver, IntelliJ IDEA, Slidev.
- Environnement de réalisation : cluster Kubernetes personnel sous Talos, Cilium, Traefik, Argo CD, Helm, stockage local-path. Les versions et capacités effectives seront relevées sur le cluster avant tout choix de configuration.
- Le REX initial est basé sur HashiCorp Vault en entreprise. La démo doit reproduire les mécanismes avec OpenBao. Ne pas présenter comme déjà validé ce qui ne l'est pas encore avec OpenBao.
- Le scénario réaliste utilise des credentials PostgreSQL de 1 heure. Le scénario final reprend la référence à Mission Impossible avec un lease de 5 secondes, sous réserve de validation réelle.

### Abstract de référence

Votre mission, si vous l'acceptez : ne plus jamais gérer un mot de passe PostgreSQL à la main.

Qui n'a jamais retrouvé un compte PostgreSQL d'un collègue parti depuis plusieurs mois, ou un mot de passe qui n'a pas changé depuis la mise en service de la base ? Les comptes nominatifs, c'est propre sur le papier, mais en pratique il faut les créer, les maintenir et penser à les supprimer base par base... et on finit toujours par en oublier.

Avec OpenBao, l'utilisateur s'authentifie avec son compte d'entreprise et demande un accès à une base. OpenBao crée alors à la volée un utilisateur PostgreSQL avec les bons droits et lui transmet les identifiants. Une heure plus tard, ce compte disparaît tout seul. Même le compte qu'OpenBao utilise pour faire tout ça a un mot de passe que personne ne connaît.

Je vous montrerai comment mettre en place cette solution avec PostgreSQL et OpenBao, mais surtout comment la rendre utilisable au quotidien : pour un dev, se connecter à une base depuis DBeaver ou IntelliJ, c'est juste un double-clic. La différence, c'est qu'il n'a plus de mot de passe à retenir, et les équipes infra, plus de comptes à nettoyer.

Cet abstract est la version de travail la plus récente. Si les tests contredisent la suppression à une heure ou la compatibilité des clients, proposer une correction explicite à l'auteur sans modifier silencieusement le texte.

## 2. Instructions pour OpenCode

Utiliser ce fichier comme cahier des charges. Ne pas tout implémenter en une seule fois.

1. Lire les éventuels `AGENTS.md`, le README et les fichiers existants du dépôt, puis inventorier l'environnement en lecture seule.
2. Proposer le plan précis de la phase courante, ses fichiers et ses commandes. Demander validation **avant toute modification réelle du cluster**, notamment l'application de manifests, l'installation Helm, la création de secrets, la rotation de mots de passe, les tests de panne et la suppression de ressources.
3. Privilégier GitOps avec Argo CD si c'est déjà la manière dont ce cluster est géré. Les opérations interactives OpenBao et les secrets restent hors du Git non chiffré. Ne jamais activer une synchronisation automatique ou le prune sur un périmètre non validé.
4. Ne jamais supposer que le contexte `kubectl` courant est le bon. Le vérifier à chaque script qui modifie le cluster. Isoler toutes les ressources de la démo, utiliser des noms dédiés, ne pas réutiliser de base, compte, rôle, token ou secret existants.
5. Vérifier la documentation de la version sélectionnée avant d'écrire une commande, un manifeste, des valeurs Helm ou une policy. Épingler les versions (charts, images, plugin, CLI, clients, Slidev). Ne pas utiliser `latest`. Ne pas inventer les sorties de commandes ou des noms de clés de chart.
6. À la fin de chaque phase, effectuer les tests d'acceptation, mettre à jour une checklist et enregistrer dans `docs/validation.md` les versions, résultats réels, écarts, problèmes et décisions. Ne pas déclarer une phase terminée tant que les critères ne sont pas atteints ou les écarts acceptés.
7. Écrire des scripts documentés, idempotents lorsque possible, avec contrôles préalables, erreurs explicites, délais bornés et nettoyage des ressources temporaires. Pas de secrets imprimés, pas de `set -x` autour des identifiants, pas de mots de passe dans les arguments des processus, les commits, les screenshots ou les échanges avec un LLM.
8. Utiliser uniquement des données fictives et des identités de démonstration. Ne transmettre ni kubeconfig ni token à OpenCode/ChatGPT. Lorsque des secrets doivent être manipulés, fournir une commande à exécuter localement ou utiliser un mécanisme sécurisé déjà approuvé, sans afficher leur valeur.
9. Garder la solution simple et portable : Kubernetes héberge la démo mais l'installation d'OpenBao, la HA et l'administration Talos ne font pas partie du sujet du talk.
10. Ne pas changer le nom du dépôt, le titre ou l'abstract sans accord. Conserver le style de README du talk Talos et indiquer les ressources en cours de préparation.

**Premier échange attendu d'OpenCode :** un inventaire des fichiers existants, les questions restant ouvertes, les commandes de reconnaissance en lecture seule et une proposition détaillée de phase 0. Ne pas déployer immédiatement.

## 3. Architecture cible

```text
Poste développeur (Linux/macOS/Windows)
  | script shell / batch lancé manuellement
  | bao login (identité de démo / OIDC si disponible)
  v
Fichier token local, privé et à durée de vie limitée
  |
  | DBeaver / IntelliJ : lecture du fichier, appel HTTPS
  v
OpenBao API : GET /v1/database/creds/<role>
  | policy : autorisation du chemin demandé
  | Database Secrets Engine : création du rôle PostgreSQL
  v
PostgreSQL : rôle LOGIN temporaire + appartenance à un rôle de groupe
  ^
  | connexion SQL avec username/password temporaires
  |
DBeaver / IntelliJ (identifiants reçus d'OpenBao)

Expiration : OpenBao déclenche la révocation dans PostgreSQL.
```

Le client SQL ne lance pas le script. Il lit le token existant et demande lui-même les identifiants PostgreSQL. Une connexion peut réutiliser des credentials en cache jusqu'à leur expiration, selon le plugin. L'authentification initiale est manuelle ; son renouvellement en tâche planifiée n'est qu'une piste, à traiter hors du périmètre initial (OIDC interactif ne s'automatise pas simplement).

### Proposition de paramètres à valider

| Paramètre | Valeur proposée |
|---|---|
| Namespace dédié | `talk-openbao` |
| OpenBao | Instance séparée, chart officiel Helm, 1 replica persistant, hors dev mode pour la démo finale |
| PostgreSQL | Instance dédiée, une seule replica, base `mission_demo`, schéma `mission` |
| Stockage | PVC local-path distinct pour chaque service ; accepter l'affinité au noeud et prévoir une remise en route |
| Adresse OpenBao | Nom DNS dédié avec HTTPS de confiance, à décider après audit des flux existants |
| Accès PostgreSQL | ClusterIP + port-forward local au départ ; pas de publication Internet |
| Mount database | `database/` sur l'instance de démo uniquement |
| Connection name | `postgresql-demo` |
| Rôles OpenBao | `readonly`, `readwrite`, `mission-impossible` ; rôle `quick-test` facultatif |
| Rôles de groupe PostgreSQL | `mission_ro`, `mission_rw` (NOLOGIN) |
| Compte technique PostgreSQL | `bao_manager`, LOGIN, privilèges strictement nécessaires |
| Authentification | `userpass` pour les tests initiaux ; OIDC de démo pour le scénario d'entreprise si réalisable |
| Token utilisateur | par exemple 2 h, max 4 h, service token non privilégié ; choix à valider |
| Credentials standards | TTL 1 h, max TTL 1 h pour illustrer une durée fixe |
| Credentials de test | TTL 30 s ou 60 s pendant la mise au point, puis 5 s pour le final |

Une installation HA n'est pas nécessaire. Le cluster dispose de stockage local, pas de stockage distribué ; ne pas installer Longhorn ou modifier Talos pour ce talk. Réutiliser un IdP personnel existant si disponible et adapté ; sinon envisager un IdP léger de démo avec des identités fictives, ou conserver `userpass` en expliquant la différence.

## 4. Arborescence prévisionnelle du dépôt

Adapter aux fichiers déjà présents, sans écrasement. Cette arborescence est un objectif, pas un état existant.

```text
.
├── README.md
├── LICENSE                  # CC BY 4.0 : supports / docs
├── LICENSE-CODE             # Apache-2.0 : code / configuration
├── .gitignore
├── slides/
│   ├── slides.md
│   ├── package.json
│   ├── public/
│   └── dist/                 # build, politique de publication à décider
├── demo/
│   ├── kubernetes/
│   │   ├── namespace.yaml
│   │   ├── openbao/          # versions, values Helm, manifests éventuels
│   │   ├── postgresql/       # workload, PVC, Service et config non secrète
│   │   ├── network-policies/
│   │   └── argocd/           # si applicable
│   ├── openbao/
│   │   ├── policies/         # HCL
│   │   ├── roles/            # JSON/SQL templates
│   │   └── scripts/          # configuration des moteurs et de l'auth
│   ├── postgresql/
│   │   └── init/             # SQL, données fictives et groupes de droits
│   ├── clients/
│   │   ├── linux-macos/      # login.sh
│   │   ├── windows/          # login.bat, éventuellement helper PowerShell
│   │   └── README.md         # configuration des deux clients
│   ├── scripts/              # runbook 00-09, reset et teardown ciblés
│   └── tests/                # tests automatiques et outils de mesure
└── docs/
    ├── architecture.md
    ├── versions.md
    ├── validation.md
    ├── security.md
    ├── runbook.md
    └── troubleshooting.md
```

Les slides, schémas, README et documentation pédagogique sont sous CC BY 4.0 ; les scripts, manifests, HCL, SQL et exemples de code sous Apache-2.0. Les éléments tiers conservent leurs licences. Ajouter les textes officiels et des mentions claires, sans copier de contenu propriétaire ou d'assets de films. Ne pas inclure de secrets dans `.env.example` ou `.gitignore` seul ; prévoir également un contrôle de secrets avant commit.

## 5. Phase 0 - Reconnaissance et choix d'environnement

### Actions

- [x] Vérifier le dépôt local, sa branche, l'état Git et ses conventions. — Inventaire initial hors Git, puis initialisation et intégration à `origin/main` documentées dans `docs/validation.md`.
- [x] Relever le contexte et les capacités du cluster, sans modifier quoi que ce soit : — Inventaire `kubectl` réalisé avec le compte dédié en lecture seule, voir `docs/versions.md` et `docs/validation.md`.

```bash
kubectl config current-context
kubectl version
kubectl get nodes -o wide
kubectl get namespaces
kubectl get storageclass
kubectl get pods -A
kubectl get resourcequota -A
kubectl get ingressclass
kubectl get services -A
helm list -A
```

- [x] Exécuter `helm list -A` avec le compte administrateur et relever la version Helm du poste — Sortie obtenue et **admin aligné sur v3.22.2** dans `/usr/local/bin/helm-v3.22.2`, sandbox également v3.22.2 ; releases Argo CD/Cilium/Traefik relevées.
- [x] Vérifier les versions Talos, Cilium, Argo CD et Traefik présentes, les requests/limits et la place disponible sur les noeuds et PVC (sans afficher de configuration secrète). — Versions et mesures relevées ; espace disque mesuré sur `<NODE_IDP>` et `<NODE_APP>`, largement suffisant pour les 4 Gi proposés.
- [x] Identifier le flux depuis le MacBook jusqu'aux services : LAN, VPN, SSH, HAProxy, Traefik, DNS et TLS. Si HAProxy termine TLS puis relaie en HTTP, analyser le risque pour le token OpenBao ; ne pas envoyer de secrets sur un réseau non fiable. Pour le lab, préférer un tunnel/port-forward protégé ou un flux TLS jusqu'au backend avec CA vérifiée. — Architecture documentée dans `docs/architecture.md` : frontend HTTPS 443 conservé, HTTP restreint sur réseau administré (déviation acceptée), split DNS interne validé et wildcard renouvelé hors cluster. Routes OIDC **désactivées jusqu'à validation de l'ACL back-channel** dans `docs/ha-proxy-oidc.md`. Contrôles publics et tests de non-régression à mettre en œuvre en phase 1.
- [x] Vérifier les autorisations Kubernetes nécessaires au déploiement et décider entre application GitOps dédiée et Helm manuel. Éviter les droits cluster-admin pour les scripts de démo courante. — **Helm manuel choisi et justifié** : Argo CD est volontairement scalé à zéro (trop de ressources/plantages) et doit être déplacé vers un nouveau cluster. Droits de l'identité de déploiement à définir en phase 1.
- [x] Choisir des versions stables supportées de PostgreSQL, OpenBao, chart et CLI en fonction des ressources disponibles. Inspecter le chart officiel via `helm show chart` et `helm show values` sur la version choisie. Vérifier les images ARM/x86 selon le poste et les noeuds. — Candidats documentés : OpenBao v2.7.4, chart 0.30.9, Helm v3.22.2, CLI bao v2.7.4, PostgreSQL 18.7/`postgres:18.7-trixie` ; chart inspecté/linté et images AMD64 vérifiées. Disque validé ; installation et tests du CLI bao planifiés en phase 1.
- [x] Identifier les plugins Vault réellement utilisés dans l'entreprise, les éditions et versions DBeaver/IntelliJ qui seront disponibles sur le poste du talk. Vérifier les plugins candidats `premium-minds/dbeaver-vault` et `premium-minds/datagrip-vault-plugin` (sources en fin de document) ; ils documentent les secrets dynamiques et l'usage d'un fichier token, mais leur compatibilité OpenBao n'est pas démontrée. — macOS, DBeaver **Community Edition 26.3.0** et `premium-minds/dbeaver-vault` build **1.0.0.202612110155** identifiés. Plugins Premium Minds également utilisés en entreprise pour DBeaver et IntelliJ/DataGrip. IntelliJ reporté faute de licence de test : ne pas promettre les deux clients sans validation.
- [x] Vérifier l'IdP disponible, la possibilité de créer un client OIDC dédié et des identités fictives. Ne pas connecter l'IdP de l'entreprise au homelab. — OIDC privilégié avec **Authelia retenu** ; Microsoft Entra/365 de l'entreprise exclu et `userpass` conservé en secours.
- [x] Évaluer **Authelia** comme IdP de démo dédié : **chart 0.11.23/app 4.39.24 retenu sur `<NODE_IDP>`**, image AMD64 vérifiée, ressources/PVC, namespace, DNS/TLS, client OIDC, callback CLI et identités fictives. — Déviation `--skip-schema-validation` acceptée, mais revue des values et server dry-run obligatoires car `helm lint` échoue (issue #447). Enveloppe candidate 250m/256Mi requests, 500m/512Mi limits et 1Gi, à mesurer au login ; `userpass` en secours.
- [x] Définir les noms/ports, besoins CPU/RAM/PVC, certificats, chemin de token, sauvegarde et limites avec l'auteur. — Proposition globale dans `docs/architecture.md` : OpenBao/PostgreSQL sur <NODE_APP>, Authelia sur <NODE_IDP>, total 450m/512Mi requests, 1 CPU/1Gi limits et 4Gi. Token `~/.config/talk-openbao/token` retenu ; disque, SAN, renouvellement quotidien et DNS/hairpin validés. **Déviation de phase 1 acceptée : sauvegardes PVC quotidiennes sans chiffrement**, avec copies hors nœud à accès restreint, secrets d'unseal séparés et restauration testée obligatoires.

**Validation :** fiche `docs/versions.md` initiale, architecture et mode de déploiement validés ; budget de ressources raisonnable ; aucun changement cluster effectué avant accord. — **Phase 0 validée par l'auteur et accès de reconnaissance nettoyé ; détails dans `docs/validation.md`.**

## 6. Phase 1 - Infrastructure minimale isolée

> Plan détaillé et arbitrages dans `docs/phase-1-plan.md`. Étapes séparées : 1A OpenBao, 1B PostgreSQL, 1C POC Authelia privé. Aucune application sans validation explicite de chaque manifest.

### 1A. Préparation et déploiement OpenBao

- [ ] Créer le namespace dédié après validation explicite. Appliquer labels, quotas/limites raisonnables, service accounts minimaux et NetworkPolicies compatibles avec Cilium. Prévoir DNS et flux nécessaires (client, OpenBao vers PostgreSQL, IdP si retenu).
- [ ] Créer une instance de démonstration via chart officiel OpenBao, en mode standalone persistant. Une instance jetable dev avec token temporaire peut servir à un POC privé, mais ne pas la publier ni l'utiliser pour la démonstration définitive.
- [ ] Établir la configuration TLS (certificats de confiance, noms DNS corrects, renouvellement) ; pas de `BAO_SKIP_VERIFY`, pas de `sslmode=disable` pour un flux non protégé. Pas de LoadBalancer/Ingress public par défaut.
- [ ] Configurer PVC, probes, requests/limits, service ClusterIP, journalisation et eventuelle collecte existante. Pas d'injector ni d'operator supplémentaires sans justification.
- [ ] Initialiser OpenBao une seule fois, conserver les clés d'unseal et le token root hors Git et hors logs, dans un emplacement sécurisé contrôlé par l'auteur. Documenter l'unseal après redémarrage. Créer un mode d'administration dédié aux opérations de configuration ; ne pas utiliser le token root pour les clients SQL ou les démos quotidiennes.
- [ ] Activer un audit device adapté au lab, préserver les valeurs sensibles (pas de raw logging) et prévoir la rotation/limitation des logs. Ne pas publier les audits bruts.
- [ ] Contrôler que le pod est prêt, non scellé et accessible par le canal prévu. `bao status`, endpoint `/v1/sys/health` et accès client avec CA valide. Tester un redémarrage et la reprise avec unseal si nécessaire, sans toucher aux autres workloads.

### 1B. PostgreSQL

- [ ] Déployer PostgreSQL dédié (StatefulSet + PVC + ClusterIP ou méthode déjà maîtrisée). Sélectionner une image/version précise ; initialisation et paramètres déclaratifs. Pas de base de production.
- [ ] Générer un mot de passe de bootstrap aléatoire et le conserver dans un mécanisme de secrets approuvé. Ne pas le mettre dans le manifeste Git. Vérifier la politique de sauvegarde et de restauration ; stockage local = perte possible lors d'une panne du noeud. — **Déviation acceptée : sauvegardes PVC quotidiennes sans chiffrement**, avec copies hors nœud à accès restreint, secrets d'unseal séparés et restauration testée obligatoires ; risque de lecture des copies documenté.
- [ ] Configurer SCRAM, accès réseau limité, TLS selon flux et CA de confiance, logs sans mots de passe ni requêtes contenant les secrets. Interdire `trust` sur les connexions réseau concernées. — **Déviation de phase 1 acceptée par l'auteur : SCRAM sans TLS uniquement sur le réseau interne administré**, avec NetworkPolicies et `sslmode=prefer` côté OpenBao ; PostgreSQL reste non public et retour au certificat interne si les contrôles échouent. Plan détaillé : `docs/phase-1-plan.md`.
- [ ] Tester DNS du service, readiness, connexion OpenBao -> PostgreSQL, puis connexion depuis le Mac (par exemple `kubectl -n talk-openbao port-forward svc/<service-pg> 15432:5432` avec TLS/hostname correctement configurés ; adapter au nom véritable). Ne pas ouvrir de port PostgreSQL public.
- [ ] Vérifier que les services ne sont pas accessibles depuis des workloads non autorisés, tout en laissant fonctionner DNS et flux approuvés.

**Validation :** OpenBao unsealed, PostgreSQL opérationnel, ressources dans le namespace dédié, communications et restrictions réseau validées, PVC persistants ; accès du poste fonctionnel. Relevé des versions et des commandes exactes.

## 7. Phase 2 - Modèle PostgreSQL et least privilege

- [ ] Créer `mission_demo`, un schéma `mission`, propriétaire stable NOLOGIN et quelques tables fictives (par exemple `mission.agents`, `mission.missions`). Préparer des données et permissions répétables par scripts SQL.
- [ ] Créer `mission_ro` et `mission_rw` en NOLOGIN. Attribuer CONNECT sur la base, USAGE sur le schéma, SELECT pour la lecture seule, et DML strictement nécessaire pour RW. Accorder l'usage des séquences si nécessaire. Définir les default privileges pour les futurs objets du bon propriétaire, sans accorder de propriété aux utilisateurs temporaires. Retirer les privilèges PUBLIC inutiles uniquement dans le lab, y compris création dans les schémas et accès aux autres bases de l'instance selon les besoins. Rappel : les rôles PostgreSQL sont globaux à l'instance, pas à une seule base.
- [ ] Créer `bao_manager` distinct du superutilisateur et des propriétaires. Autoriser LOGIN, CREATEROLE et les capacités nécessaires pour accorder les seuls groupes de droits ciblés (par exemple ADMIN OPTION sur ces groupes, vérifier les règles de la version PostgreSQL sélectionnée). Tester la création et suppression de rôles générés par ce compte. Ne pas attribuer SUPERUSER, CREATEDB, REPLICATION ou BYPASSRLS par facilité. Si une permission supplémentaire est indispensable, la justifier et la tester spécifiquement.
- [ ] Prévoir un compte admin/observateur distinct, réservé aux opérations de test, qui inspecte `pg_roles`, `pg_auth_members` et `pg_stat_activity` sans exposer de hashes de mots de passe. Ne pas donner ces fonctions privilégiées aux développeurs.
- [ ] Vérifier que les rôles générés ne peuvent pas devenir superuser, créer des rôles/bases, posséder des objets ou accéder à d'autres schémas hors périmètre. Tester les droits avec les connexions de chaque rôle et pas seulement avec un compte admin.

Exemple de requêtes d'observation à adapter :

```sql
SELECT current_user, session_user, current_database();
SELECT rolname, rolcanlogin, rolvaliduntil
FROM pg_roles WHERE rolname = :'username';
SELECT pg_has_role(:'username', 'mission_ro', 'MEMBER');
SELECT pid, usename, state FROM pg_stat_activity WHERE usename = :'username';
```

Pour le test RW, utiliser une transaction avec `ROLLBACK` ou une donnée dédiée. Éviter toute création d'objets par les rôles dynamiques : la propriété d'objets et les grants directs compliquent la révocation.

**Validation :** le RO lit mais ne modifie pas, le RW modifie les données autorisées mais ne fait pas de DDL ni de gestion de rôles ; le compte technique crée et révoque ses rôles sans superuser. Les tests échouent correctement lorsqu'un droit manque.

## 8. Phase 3 - Database Secrets Engine OpenBao

### 3A. Activation et configuration

- [ ] Configurer l'environnement CLI avec `BAO_ADDR`, la CA vérifiée et un token opérateur dédié, sans exporter sa valeur dans des fichiers partagés. Identifier la méthode sécurisée d'injection du mot de passe bootstrap de `bao_manager` (stdin / fichier temporaire privé / mécanisme de secrets), pas de valeur en clair sur la ligne de commande.
- [ ] Activer le moteur une seule fois : `bao secrets enable -path=database database` sur l'instance de démo. Si déjà activé, vérifier le type avant de poursuivre.
- [ ] Configurer `database/config/postgresql-demo` avec `plugin_name=postgresql-database-plugin`, URL `postgresql://{{username}}:{{password}}@<service-pg>:5432/mission_demo` et paramètres TLS adaptés, username `bao_manager`, bootstrap password via canal protégé, `allowed_roles` explicitement limité à la liste prévue, vérification de connexion activée. Vérifier les options SCRAM, certificat et rotation supportées par le plugin de la version installée.
- [ ] Configurer le rôle `readonly`, le rôle `readwrite`, et le rôle de test court distinct. Les `creation_statements` doivent créer un rôle LOGIN unique, en lui attribuant les droits du groupe approprié. Le plugin fournit les variables `{{name}}`, `{{password}}`, `{{expiration}}`. Vérifier l'échappement et la gestion du mot de passe (préférer les mécanismes sûrs du plugin, SCRAM si supporté). Exemple de SQL de départ à tester :

```sql
CREATE ROLE "{{name}}" WITH LOGIN PASSWORD '{{password}}' VALID UNTIL '{{expiration}}';
GRANT mission_ro TO "{{name}}";
```

- [ ] Définir `default_ttl=1h`, `max_ttl=1h` pour le rôle de démo normal. Vérifier le max TTL global et celui du mount, et la durée restante du token parent. Ne pas supposer que le lease ne peut jamais être raccourci par d'autres contraintes.
- [ ] Tester d'abord la révocation par défaut du plugin. Si nécessaire, définir des `revocation_statements` adaptés à PostgreSQL et aux droits du compte technique. Distinguer invalidation (`NOLOGIN` / expiration), suppression du rôle et terminaison des sessions. N'ajouter de terminaison de sessions qu'après validation du besoin et des permissions. Ne jamais utiliser un `DROP OWNED` ou `REASSIGN OWNED` généralisé sur une instance partagée ; si nécessaire, traiter explicitement les dépendances dans le lab.
- [ ] Prévoir les statements de renouvellement uniquement si le scénario prévoit des renouvellements ; tester l'effet réel sur `rolvaliduntil` et `max_ttl`.
- [ ] Consulter les valeurs de configuration sans afficher de secrets. Les scripts doivent lire les fichiers SQL/JSON versionnés et intégrer des vérifications avant de réécrire un rôle existant.

### 3B. Premier test de génération

- [ ] Exécuter `bao read -format=json database/creds/readonly` avec un token autorisé. Capturer la réponse une seule fois de façon sécurisée ; chaque lecture génère de nouveaux credentials. Ne jamais refaire un `read` distinct pour récupérer le username puis le password.
- [ ] Extraire `lease_id`, `lease_duration`, `renewable`, `data.username` et `data.password` depuis la même réponse JSON. Ne pas loguer `data.password` ou le JSON complet. Nettoyer les variables/fichiers temporaires après usage.
- [ ] Vérifier `pg_roles`, `pg_auth_members` et `rolvaliduntil`, puis établir une vraie connexion TCP avec le mot de passe généré (pas de socket local trust/peer). Vérifier que le rôle RO ne dispose que des bonnes permissions.
- [ ] Générer un second accès et vérifier qu'il s'agit d'une nouvelle identité. Refaire le test RW. Avec un token de test, vérifier que les identifiants se révoquent bien via le lease correspondant : `bao lease revoke <lease_id>` (opérateur autorisé), suivi d'un contrôle SQL et d'une tentative de reconnexion.
- [ ] Répéter avec un TTL de 30 secondes ou 1 minute pour mesurer le comportement naturel avant d'essayer les 5 secondes.

**Validation :** génération fonctionnelle et unique à chaque appel, accès effectif avec droits conformes, expiration et révocation observées, pas de secrets dans les logs.

## 9. Phase 4 - Rotation du compte technique

- [ ] Après une génération réussie, tester la rotation du mot de passe du compte utilisé par OpenBao : `bao write -force database/rotate-root/postgresql-demo` avec une identité opérateur autorisée. « Root » désigne ici les credentials de la connexion du moteur, pas le compte superutilisateur PostgreSQL ni le token root OpenBao.
- [ ] Vérifier que l'ancien mot de passe bootstrap ne permet plus une nouvelle authentification TCP SCRAM. Éviter de confondre une session existante ou un pool encore connecté avec une nouvelle authentification.
- [ ] Vérifier qu'OpenBao se reconnecte avec le nouveau mot de passe et génère/révoque de nouveaux rôles (fermer proprement les connexions du plugin ou redémarrer le service de démo selon la procédure documentée et validée). Ne pas lire/extraire le nouveau secret pour en connaître la valeur.
- [ ] Supprimer/mettre à jour le bootstrap secret devenu obsolète selon la procédure approuvée ; ne pas le réappliquer au prochain sync GitOps. Vérifier le comportement après restart et réconciliation : ne surtout pas réinjecter l'ancien mot de passe à chaque exécution.
- [ ] Documenter une procédure de récupération administrative pour le lab si la rotation échoue ou si OpenBao perd son état. Prévoir la restauration coordonnée des états PostgreSQL et OpenBao.

**Validation :** ancien mot de passe inutilisable pour une nouvelle connexion ; création et révocation de credentials toujours possibles, y compris après reconnexion du moteur. La rotation ne casse pas l'idempotence du bootstrap.

## 10. Phase 5 - Vérification anticipée du final à 5 secondes

Cette phase est prioritaire après le POC minimal : ne pas attendre la préparation finale des slides pour vérifier le titre. L'API OpenBao accepte des TTL exprimés en secondes, mais une valeur de 5 s n'est pas une garantie de suppression SQL à T+5 s. PostgreSQL n'invalide, via `VALID UNTIL`, que l'authentification par mot de passe ; les sessions existantes sont un sujet distinct. Une marge interne dans le calcul de `{{expiration}}` ou un délai de traitement de la révocation est possible selon la version. Vérifier la valeur réellement envoyée au serveur, et si nécessaire le code source du plugin/engine au tag retenu. Ne pas présumer que le lease et `rolvaliduntil` sont égaux.

### 5A. Rôle spécial

- [ ] Créer `mission-impossible` avec des permissions RO et les mêmes mécanismes de création/révocation que `readonly`, mais `default_ttl=5s`, `max_ttl=5s`.
- [ ] Vérifier les valeurs retournées par la lecture du rôle et de l'API, ainsi que l'absence de renouvellement automatique dans ce scénario. Utiliser un token suffisamment valide pour ne pas confondre expiration du token et du credential.
- [ ] Préparer un outil de mesure automatisé (Python ou Go, ou shell avec `psql` et horloge monotone fiable). Choisir après évaluation ; si shell, faire attention aux portabilités macOS/Linux pour les mesures sub-secondes et aux temps de démarrage de `psql`. Garder les mots de passe hors des logs et des arguments. Pour `psql`, utiliser un fichier `PGPASSFILE` temporaire protégé et supprimer en fin de test ; avec un driver, conserver les credentials en mémoire. Utiliser un canal d'observation admin distinct, de préférence déjà connecté.

### 5B. Expérience mesurée

L'outil doit effectuer **une seule demande de credential** (pas de régénération implicite ni de pool réutilisé) et :

1. Noter l'horloge monotone et l'heure UTC avant/après la requête ; relever `lease_duration` et, avec l'identité opérateur si utile, l'expiration vue par OpenBao. Ne pas imprimer le mot de passe.
2. Tenter immédiatement une connexion fraîche avec les credentials et réaliser `SELECT current_user`. Mesurer le délai CPU/réseau. Inspecter le rôle avec l'observateur.
3. Relever `rolvaliduntil` et l'heure du serveur PostgreSQL (`clock_timestamp()`) pour comparer l'échéance réelle côté serveur à celle du lease. Tenir compte de la latence et synchronisation des horloges.
4. Effectuer un compte à rebours **depuis l'émission effective du credential**, pas cinq secondes ajoutées artificiellement au temps de connexion. Il devra éventuellement débuter à 4 ou 3 si la connexion a consommé du temps.
5. Faire des tentatives de nouvelles connexions toutes les 200-500 ms autour de T+5 s, en bornant la durée/charge du test. Identifier le premier refus d'authentification et son motif ; un timeout réseau ou une panne de service n'est pas une preuve d'expiration.
6. Interroger `pg_roles` à intervalles bornés pour mesurer quand le rôle disparaît. Contrôler le lease avec l'opérateur (sans divulguer son identifiant complet en public). Si la révocation prend plusieurs secondes de plus, afficher les deux échéances honnêtement.
7. Conserver une connexion ouverte avant T+5 s dans un test séparé, puis lancer une requête après expiration. Observer si elle survit, échoue ou a été interrompue ; tester les effets de la révocation selon la configuration et distinguer le résultat du test de nouvelles connexions.
8. Nettoyer/revoke les leases restants et vérifier l'absence de rôles orphelins dans le périmètre de démo. Si révocation en échec, investiguer plutôt que masquer le résultat.

### 5C. Critères et décision sur le titre

- [ ] Répéter au minimum 10 fois dans les conditions probables du talk, puis après un redémarrage/reconnexion normale ; noter taux de connexion initiale réussie, intervalle mesuré du premier refus, délai de disparition du rôle, écarts et motifs. Enregistrer uniquement des résultats anonymisés (JSON/CSV sans mots de passe, tokens ni valeurs sensibles).
- [ ] Tester d'abord sans Wi-Fi de conférence, puis dans un environnement comparable avec tunnel/port-forward, afin de mesurer l'effet de la latence.
- [ ] Si 5 s fonctionnent de manière stable, conserver le titre proposé, en expliquant à l'oral que le lease expire au bout de 5 s et que la suppression effective peut prendre plus de temps.
- [ ] Si les nouvelles connexions restent encore possibles après le délai, examiner le timestamp `rolvaliduntil`, les statements et le mécanisme de révocation. En laboratoire, on peut comparer un rôle séparé qui impose explicitement une échéance PostgreSQL proche de 5 s via SQL, mais ne pas présenter cette variante comme le comportement par défaut du plugin ni gommer le problème du renouvellement et des horloges.
- [ ] Si le comportement n'est pas fiable, choisir avec l'auteur entre le titre initial (1 heure), un TTL court plus reproductible, ou une révocation explicite présentée honnêtement comme telle. Ne jamais fabriquer une démo réussie ou remplacer une mesure par un compte à rebours trompeur.

Exemple de sortie attendue du script (format illustratif, valeurs mesurées à remplacer lors de l'exécution) :

```text
[OK] Credential generated: lease = 5 s
[OK] First SQL connection successful
[INFO] PostgreSQL password expiry: <measured timestamp>
5... 4... 3... 2... 1...
[INFO] Lease expiration reached
[OK] New SQL authentication rejected at +<measured>s
[OK] PostgreSQL role removed at +<measured>s
MISSION ACCOMPLIE
```

Prévoir une répétition terminal en mode non interactif avec résultat visuel et lisible. Lors de la scène, afficher seulement les identifiants fictifs/non sensibles ou un username tronqué, les durées et les états, jamais les mots de passe ni les tokens.

**Validation :** rapport de mesures réel, résultat reproductible, décision explicite sur le titre, script retour non nul si le scénario ne se déroule pas comme attendu.

## 11. Phase 6 - Authentification et policies utilisateur

### 6A. Policy minimale et POC userpass

- [ ] Définir les policies HCL versionnées (RO, RW, final). Exemple minimal pour le RO :

```hcl
path "database/creds/readonly" {
  capabilities = ["read"]
}
```

- [ ] Prévoir les besoins de `lookup-self` / `renew-self` / `revoke-self` seulement s'ils sont utiles (la policy `default` peut déjà les fournir ; vérifier), ainsi que les éventuels endpoints strictement nécessaires au plugin client. N'accorder aucune permission large par commodité (`database/*`, `sys/*`, administration des tokens/roles/policies...). Si le client exige plus, investiguer et documenter le besoin.
- [ ] Créer deux identités de démo, par exemple `agent-reader` et `agent-writer`, via `userpass` pour les tests initiaux ; le mot de passe de login utilisateur est distinct des credentials PostgreSQL, et ne doit pas être stocké dans un script.
- [ ] Créer un token utilisateur de type service, TTL/max TTL bornés et policies adaptées. Ne pas utiliser le token admin. Vérifier avec `bao token capabilities database/creds/readonly` et tests API positifs/négatifs.
- [ ] Un utilisateur RO peut lire ses credentials et pas les credentials RW ni changer les rôles/configurations. Un token expiré/invalide doit être refusé. Ne pas donner aux utilisateurs la possibilité d'énumérer ou révoquer les leases des autres.
- [ ] Tester la révocation du token parent et vérifier les conséquences sur les leases créés avec lui. Vérifier les effets précis du type de token et des paramètres retenus.

### 6B. OIDC pour reproduire le compte d'entreprise

- [ ] Choisir après vérification : IdP personnel déjà disponible, IdP dédié à des identités fictives, ou rester sur userpass (en précisant le choix au public). Ne pas installer un gros IdP si cela compromet les ressources du cluster.
- [ ] Créer dans l'IdP une application OAuth/OIDC dédiée et ses groupes de démo, par exemple `talk-db-readers` et `talk-db-writers`. Configurer issuer, audience/client ID, client secret protégé si requis, claims et redirect URIs exactes. Pour le CLI, vérifier le callback localhost (souvent `http://localhost:8250/oidc/callback`) et son support sur Linux/macOS/Windows. Ajouter l'URI UI seulement si nécessaire.
- [ ] Activer l'auth method OIDC compatible avec la version OpenBao. Créer les rôles OIDC et le mapping des groupes/claims vers les seules policies attendues. Restreindre émetteur, audience et claims ; ne pas accepter tous les utilisateurs d'un IdP sans contrôle. Tester une identité hors groupe.
- [ ] Tester `bao login -method=oidc -path=<mount> role=<role>` depuis le poste du talk, avec navigateur et callback. Aucun secret d'entreprise dans le dépôt. Documenter les différences si une autre méthode (LDAP par exemple) est utilisée.
- [ ] Tester renouvellement/self-revoke du token selon policies, suppression de l'accès IdP et effet sur un token déjà émis. Ne pas promettre que retirer un groupe de l'IdP invalide instantanément tous les tokens actifs : mesurer et documenter le délai et la procédure de révocation explicite.

**Validation :** authentification utilisateur réelle (OIDC si retenu), séparation RO/RW, test refus d'une identité non autorisée, validité et révocation du token distinctes de celles des credentials PostgreSQL. Solution userpass conservée comme secours explicite si OIDC indisponible.

## 12. Phase 7 - Intégration DBeaver et IntelliJ (à valider tôt)

### 7A. Vérification des intégrations

- [ ] Identifier les plugins exacts et les éditions disponibles sur l'ordinateur du talk. Les intégrations Vault de Premium Minds sont des candidats sérieux (DBeaver et DataGrip/IntelliJ) ; leur documentation couvre secrets dynamiques et token file. Vérifier versions, maintenance, licence, source, compatibilité IDE et protocole OpenBao. Le mécanisme natif de secret providers de certaines éditions DBeaver peut avoir des limitations ou ne gérer que KV : ne pas le supposer compatible avec `database/creds/`.
- [ ] Installer le plugin validé sur un poste de test, depuis une source approuvée. Vérifier qu'IntelliJ dispose des outils Database appropriés et que la version/édition/licence permet l'installation. Noter les versions exactes, le mode d'installation et les dépendances hors connexion.
- [ ] Dès qu'un credential OpenBao peut être généré, faire le test réel des deux plugins avec une adresse OpenBao et l'auth userpass de démo. Ne pas attendre la fin d'OIDC. Tester les erreurs éventuelles de format de token, TLS, version d'API et parsing de réponse.
- [ ] Si un client n'est pas compatible, analyser les causes et les alternatives (version compatible, plugin alternatif maintenu, patch minimal si justifié). Ne pas promettre le double-clic dans les deux outils tant que chacun n'a pas été démontré. Si nécessaire retenir un seul client pour la scène et ajuster l'abstract avec accord.

### 7B. Scripts de connexion initiale

- [ ] Développer `login.sh` pour Linux/macOS et `login.bat` pour Windows (un helper PowerShell pour les ACL ou la gestion sûre des fichiers est possible et doit être documenté). Ils ne sont jamais exécutés par les clients SQL.
- [ ] Prérequis : CLI `bao` épinglé, validé, configuration non secrète (adresse, CA, méthode auth et rôle). Préférer un chemin token dédié distinct du prod, explicitement configuré dans les clients. La doc du CLI indique `~/.vault-token` par défaut, surcharge possible avec `BAO_TOKEN_PATH` ; vérifier sur la version concrète et éviter d'écraser le token d'un autre environnement. Le plugin peut conserver un libellé/variable `Vault` : ne pas le renommer dans l'UI artificiellement.
- [ ] Le script déclenche le login interactif ; ne saisir ni mot de passe OIDC/userpass ni token en argument. Éviter la sortie du token dans le terminal (vérifier les flags du `bao login` retenu), contrôler succès et validité avec une opération qui ne révèle pas sa valeur.
- [ ] Linux/macOS : répertoire privé, `umask 077`, fichier accessible uniquement par l'utilisateur (mode 0600), écriture atomique depuis un temporaire privé si nécessaire, ne pas suivre de lien symbolique inattendu. Windows : dossier du profil, ACL utilisateur courant avec permissions limitées ; ne pas se contenter du nom caché du fichier. Ne rien écrire dans le repo ni dans un dossier synchronisé par un cloud personnel.
- [ ] En cas d'échec du login : pas de fichier partiel ni token vide ; message explicite, préservation sûre de l'ancien token encore valide si possible. Prévoir procédure de logout/revoke explicite (effacer le fichier n'est pas révoquer le token serveur), puis suppression locale du fichier après décision. Ne pas remplacer un fichier token prod par erreur.
- [ ] Tester Linux/macOS et Windows effectivement si disponibles ; sinon indiquer clairement script Windows non testé. Pas d'automatisation en tâche planifiée à ce stade.

### 7C. Connexion des clients

- [ ] Dans chaque plugin, renseigner l'adresse HTTPS OpenBao, le CA si nécessaire, le fichier token et le chemin dynamique exact `database/creds/readonly` selon la syntaxe du plugin (vérifier si le champ attend le chemin relatif, pas `/v1/...`). Type de secret : Dynamic role, pas KV. L'URL et le port SQL pointent directement vers PostgreSQL ou son tunnel ; le token n'est pas le mot de passe SQL.
- [ ] Ne pas enregistrer statiquement les credentials PostgreSQL ni cocher une option de sauvegarde si cela court-circuite la génération dynamique. Contrôler les caches locaux, l'export des configurations et les logs du client : aucun token/password publié.
- [ ] Réaliser le scénario utilisateur exact : script lancé une fois, authentification, fichier token, double-clic sur une connexion préconfigurée, `SELECT current_user, current_database()` et consultation d'une table. Vérifier l'apparition du rôle depuis un terminal admin.
- [ ] Tester nouvelle connexion après expiration : le plugin peut cacher/réutiliser les identifiants jusqu'à expiration ; identifier comment forcer un reconnect et/ou vider le cache. Vérifier avec audit OpenBao s'il émet une nouvelle requête. Une connexion existante n'est pas nécessairement une nouvelle demande de credential.
- [ ] Tester le token expiré, token absent, mauvais chemin, CA invalide, réseau coupé. Vérifier qu'un message compréhensible invite à relancer le script et ne divulgue pas de secret. Tester indépendamment RO et RW si possible.
- [ ] Capturer des screenshots anonymisés des configurations (masquer les valeurs et données sensibles), documenter les étapes dans `demo/clients/README.md`.

**Validation :** preuve réelle du double-clic avec un token valide et aucun mot de passe SQL mémorisé par le développeur ; preuve que le plugin appelle directement OpenBao et que le token est renouvelable manuellement. Indiquer explicitement quels OS/clients/versions ont été testés.

## 13. Phase 8 - Tests de robustesse, sécurité et exploitation

Réaliser les scénarios uniquement sur les ressources dédiées, avec accord préalable pour les tests destructifs ou d'interruption. Documenter le comportement constaté, pas simplement attendu.

| Test | Vérifications attendues |
|---|---|
| Leases standards | TTL 1 h configuré, expiration réelle d'un lease court, max TTL et éventuel renouvellement conformes |
| Révocation manuelle | Le lease ciblé est révoqué ; nouvelle connexion refusée ; rôle supprimé ou échec expliqué |
| Session déjà ouverte | Tester une requête avant/après expiration, comparer à une nouvelle connexion ; distinguer révocation et fermeture de session |
| Identité sans droits | Pas d'accès à une policy/role non autorisé (HTTP 403 attendu), pas de privilège SQL excessif |
| Révocation du token | Comportement des leases associés, du client SQL et de ses caches |
| OpenBao indisponible/scellé | Pas de génération de nouveaux credentials ; comportement des credentials existants et de `VALID UNTIL` ; reprise et révocations en retard |
| PostgreSQL indisponible | Échec de génération explicite ; simuler un lease expirant pendant l'arrêt, observer retries/révocations après reprise |
| Dépendance PostgreSQL | Créer intentionnellement une dépendance dans un scénario isolé si pertinent, reproduire l'échec de révocation, documenter diagnostic puis nettoyage ciblé ; jamais sur une base partagée |
| Rotation | L'ancien mot de passe du manager ne fonctionne plus, le moteur se reconnecte et les leases suivants sont gérés |
| Restart | État persistant, procédure unseal, reprise OpenBao/PG après redémarrage et validation des accès |
| TLS & réseau | CA correcte, refus d'une CA incorrecte, accès interdit aux workloads illégitimes, aucun token transmis en clair sur un réseau non fiable |
| Token file | ACL/mode privé, erreurs propres, séparation des tokens, aucun secret dans les logs/exports |
| Audit | Corrélation identité OpenBao, rôle demandé, utilisateur SQL et action d'administration avec les journaux disponibles ; pas de mot de passe dans le rapport |
| Nettoyage | Plus aucun rôle dynamique/lease actif restant en fin de run, ou exceptions documentées et corrigées ; aucune modification hors namespace |

- [ ] Tester les cas de session active et de dépendances SQL indépendamment : une session active n'empêche pas systématiquement la suppression du rôle, et `DROP ROLE` ne signifie pas automatiquement une fermeture de toutes les connexions existantes. Vérifier le plugin et la version de PostgreSQL. Si le besoin métier impose une fermeture immédiate, étudier une procédure de terminaison ciblée des sessions du rôle avec les privilèges minimaux (ne pas tuer une session admin ou un rôle de groupe).
- [ ] Examiner la possibilité de surveiller le backlog/échecs de révocation via logs, métriques OpenBao disponibles et requêtes sur les rôles générés. Définir comment détecter un compte orphelin : naming pattern + ownership/lease + date, pas une suppression aveugle par préfixe.
- [ ] Définir une procédure de récupération pour les comptes orphelins (constat, vérification du lease, nouvelle tentative de révocation, traitement ciblé des dépendances, contrôle final, audit). Le force-revoke ne prouve pas une suppression du rôle SQL ; éviter de l'utiliser pour masquer un échec.
- [ ] Documenter les protections du lab qui ne constituent pas une architecture de production complète : mono-replica, local-path, unseal manuel, pas de HA, gestion des sauvegardes et accès par tunnel. En production, la haute disponibilité et le cycle de vie des tokens/identités doivent être étudiés indépendamment.

**Validation :** matrice de tests renseignée dans `docs/validation.md`, cas limites reproductibles, alertes/diagnostic documentés, aucune dépendance au SI réel.

## 14. Phase 9 - Industrialiser le runbook de démonstration

Créer des scripts numérotés inspirés du précédent talk Talos. Les noms sont proposés, à adapter au repo. Séparer les commandes d'administration (préparation), les démos utilisateur et les tests. La scène ne doit pas nécessairement exécuter tous les scripts de bootstrap.

| Script proposé | Fonction |
|---|---|
| `00-preflight.sh` | Vérifie contexte/namespace, outils, accès réseau, état de santé, CA et ressources ; lecture seule |
| `01-deploy-lab.sh` | Applique les manifests/Helm via méthode validée, attend readiness ; facultatif si GitOps assure cette étape |
| `02-bootstrap-postgresql.sh` | Initialise données et groupes de droits, compte manager avec secret protégé |
| `03-configure-openbao.sh` | Configure moteur, connexion, rôles, policies ; ne pas tourner une seconde fois avec l'ancien password après rotation |
| `04-demo-credentials.sh` | Génère un compte, affiche username/TTL sans secret, crée une connexion TCP, montre les droits |
| `05-demo-revocation.sh` | TTL court (30-60 s) ou révocation opérateur explicite, observation SQL et test de connexion |
| `06-demo-rotate-manager.sh` | Rotation approuvée, preuve ancien mot de passe refusé, preuve nouvelle génération ; pas d'affichage de secret |
| `07-demo-auth.sh` | Démonstration du CLI et du fichier token ; les clients se connectent séparément |
| `08-mission-impossible.sh` | Orchestration de l'expérience mesurée à 5 s et du compte à rebours ; appelle l'outil de mesure |
| `09-verify-lab.sh` | Vérifie que le lab est prêt, roles et policies conformes, pas de leases/roles orphelins détectés |
| `90-reset-demo.sh` | Révoque uniquement les leases de test identifiés, nettoie les données fictives et remet la démo en état |
| `99-teardown-lab.sh` | Désinstalle uniquement les ressources du talk, avec confirmation explicite ; suppression PVC séparée et volontaire |

### Exigences des scripts

- [ ] `set -euo pipefail` ou équivalent adapté, contrôles d'existence, paramètres valides, `trap` de nettoyage (sauf pièges documentés), retries bornés, codes retour vérifiables. Utiliser un contexte `kubectl` explicite, refuser un namespace ou contexte non attendu.
- [ ] Idempotence : la configuration initiale doit être reproductible mais ne pas réinitialiser une instance OpenBao, ne pas recréer le manager avec son password bootstrap après rotation, ne pas casser des leases existants. Séparer `init` et `configure/verify`.
- [ ] Secrets : pas de mots de passe dans l'historique shell, manifests Git, arguments de process, stdout ou logs; filtrer les outputs de `bao read -format=json`, garder fichiers temporaires privés hors repo. S'assurer que les outils demo-magic / enregistrement terminal ne rejouent ni n'affichent des commandes avec des secrets.
- [ ] Option `--dry-run` pour les opérations de déploiement/nettoyage si faisable ; confirmation explicite pour tout delete, rotate, test panne. La suppression d'un namespace ou PVC n'est pas un mode reset courant.
- [ ] Installer/gérer les dépendances propres au lab par méthode validée sur Talos (pas de commandes d'installation sur les noeuds Talos immuables). Utiliser un poste admin ou job/pod de test dédié. Sur macOS, tenir compte des différences BSD/GNU.
- [ ] Exécuter shellcheck et les tests pertinents, validation YAML/Helm template/lint, vérification d'absence de secrets et revue manuelle. Vérifier sur l'environnement réel en répétant la chaîne, à partir d'une installation neuve puis d'une existante. Les simulations ne remplacent pas ces tests.
- [ ] Documenter les commandes exactes de replay, leurs prérequis, droits et sorties attendues dans `docs/runbook.md`. Pour les opérations administratives live, utiliser un token opérateur limité ; pour le double-clic et les tests de droits, un token développeur.

**Validation :** un run complet de bout en bout fonctionne sans modification manuelle imprévue, le reset est reproductible et non destructif hors lab, le teardown est validé sur instance de test avec autorisation. Aucun secret dans le repo.

## 15. Phase 10 - Préparation de la présentation et des démonstrations live

### Déroulé proposé (45 minutes)

| Temps | Contenu | Support / preuve |
|---|---|---|
| 0-5 min | Votre mission, si vous l'acceptez : le problème des comptes oubliés et statiques | Slides et exemple fictif |
| 5-10 min | Démo d'ouverture : connexion en un double-clic | DBeaver ou IntelliJ, `SELECT current_user`, rôle visible dans PostgreSQL |
| 10-15 min | Comment ça fonctionne : identité, token, policy, rôle, TTL, lease | Schéma à deux parcours (authentification puis accès SQL) |
| 15-23 min | Configuration du moteur et sécurité des droits | activation, connexion PostgreSQL, grants, génération et rotation |
| 23-30 min | Démo technique de génération, permissions et expiration | CLI, SQL, tentative RO refusée, révocation |
| 30-35 min | Intégration développeur | script shell/batch, fichier token privé et configurations clients |
| 35-40 min | REX : audit, sessions actives, révocation différée, indisponibilité, limites | résultats de tests et solutions |
| 40-43 min | Démo finale : les cinq secondes, puis Mission accomplie | script automatique et mesures réelles |
| 43-45 min | Conclusion et questions | QR code vers le dépôt |

Horaires indicatifs ; vérifier le format exact du CFP, prévoir 5 minutes de questions si exigé et réduire la configuration live en conséquence. Garder la démo finale même si un autre segment doit être raccourci.

### Démo A - Ouverture

- [ ] Préparer DBeaver/IntelliJ avec profil OpenBao de démo, token utilisateur déjà validé et cache vidé selon le plugin. Pas de token admin visible, pas de fenêtre montrant des données internes.
- [ ] D'un double-clic, établir une connexion et exécuter `SELECT current_user;` puis lire une donnée fictive.
- [ ] Dans une seconde fenêtre (observation), prouver que le rôle a été généré, montrer ses droits et l'échéance, sans afficher le password. Montrer que ce n'est pas le compte utilisateur d'entreprise en tant que rôle SQL permanent.

### Démo B - Configuration et droits

- [ ] Présenter les seules commandes indispensables (moteur déjà opérationnel, config de connexion, roles, création de policy). Le serveur OpenBao et PostgreSQL sont prêts avant le talk.
- [ ] Montrer le script de génération CLI et les requêtes SQL. Démontrer qu'un droit RO autorise SELECT et refuse INSERT/DDL. Montrer brièvement la différence avec RW (transaction rollback).
- [ ] Montrer la rotation du password manager (si mise en scène fiable, via une seconde rotation approuvée ; sinon preuve enregistrée du test réel). Ne pas rejouer le bootstrap mot de passe si déjà tourné. Vérifier génération après rotation.

### Démo C - Le cycle de vie

- [ ] Utiliser le rôle de test 30-60 s, affichage lease + timestamp PostgreSQL, montrer l'expiration, une nouvelle connexion refusée et la suppression du rôle. Si le temps manque, montrer une révocation manuelle et l'annoncer comme telle.
- [ ] Décrire le cas d'une connexion déjà ouverte à l'expiration avec les résultats réels, ne pas promettre fermeture automatique si le comportement ne le garantit pas.

### Démo D - Les cinq secondes (final)

- [ ] Lancer `08-mission-impossible.sh` dans un terminal projeté, avec contexte/namespace, token et services vérifiés par preflight.
- [ ] Animer le compte à rebours réel et afficher les mesures de T+5 s, refus d'une nouvelle authentification et suppression. Si révocation encore en cours, le montrer et expliquer pourquoi ces événements sont distincts.
- [ ] Conclure avec « Mission accomplie » uniquement si les assertions ont réussi, ou présenter clairement la mesure d'écart. Ne pas sécuriser le spectacle en simulant les résultats.

### Slides et publication

- [ ] Préparer des slides Slidev dans la même logique que le talk Talos (source Markdown, build statique et option HTML autonome si réalisable avec la version retenue). Vérifier que les versions exactes de Node/npm/Slidev et les commandes de build fonctionnent réellement avant de les documenter.
- [ ] Visualiser le parcours d'authentification séparément de celui des credentials ; diagramme ou timeline du lease, `VALID UNTIL`, refus de connexion, suppression SQL. Montrer les résultats réellement mesurés dans les slides REX.
- [ ] Thème Mission Impossible discret : introduction « Votre mission, si vous l'acceptez », aperçu du vault, niveau d'habilitation, durée de la mission, effacement des accès, finale et conclusion. Utiliser des visuels originaux ou correctement licenciés ; ne pas redistribuer images, logos, musique ou séquences du film sans droits.
- [ ] Générer QR code pointant vers le nouveau repo GitHub ; ne pas inventer l'URL de slides en ligne avant publication. Publier sur talks.example.com si ce mode reste retenu.
- [ ] Préparer deux profils de terminal et un écran/desktop épuré (gros caractères, thème contrasté, désactiver notifications, masquer barre/menu affichant des identités réelles). Fermer les outils de production, utiliser exclusivement les accès de démo.
- [ ] Préparer une trace ou une vidéo courte de secours, issue d'un vrai test et explicitement présentée comme enregistrement, pour chaque démo critique. Ne pas inclure de secrets dans les vidéos, slides, captures ou notes de présentation.

## 16. Phase 11 - Fiabiliser le jour du talk et prévoir un plan B

- [ ] Le réseau de conférence peut bloquer le VPN, SSH, ports, callback OIDC ou DNS. Tester depuis un réseau externe distinct et depuis le poste exact du talk. Ne pas exposer une API OpenBao/PG de démo publiquement pour contourner ce problème. Prévoir un canal privé autorisé (VPN/tunnel), avec timeout et reconnection documentés.
- [ ] Option recommandée (si le temps le permet) : créer un mode de secours local sur le Mac avec Docker Compose, instances OpenBao et PostgreSQL dédiées, mêmes versions et scripts de configuration, données fictives, ports bindés à localhost, accès TLS adapté. Tester complètement et ne pas inclure de tokens en dur. Cela ne change pas le fait que le talk principal utilise le cluster Talos personnel. Ne pas rendre Docker obligatoire pour le scénario principal.
- [ ] Précharger le driver JDBC, le plugin, les images de secours, le build des slides et les binaires nécessaires. Tester hors ligne l'ouverture des slides et l'enregistrement de secours.
- [ ] Répéter l'ensemble de la session au moins deux fois avec chronomètre. Répéter le final plusieurs fois de suite et refaire le reset. Mesurer les temps de connexion du poste réel.
- [ ] Préparer une checklist J-7, J-1, H-1 : disponibilité du cluster, PVC, OpenBao non scellé, certificats valides, DNS, version/driver client, canal privé, comptes de démo, feuille de timings et secours. Prévoir les clés d'unseal disponibles de manière sûre si le cluster redémarre.
- [ ] Préparer un token développeur avec une durée suffisante pour l'ensemble du talk ; au besoin refaire login juste avant la scène. Vérifier le fichier et les clients sans afficher la valeur. Si token parent expire pendant une démo, expliquer et relancer l'auth plutôt que réutiliser un token root.
- [ ] Révoquer les leases et tokens de démo après le talk, vérifier l'état des rôles dynamiques, arrêter ou restreindre le lab selon le besoin. La démo doit rester testable sans ouvrir un accès persistant inutile.

## 17. Phase 12 - Finaliser le dépôt

- [ ] Mettre à jour README dans le format du talk Talos : résumé validé (avec « plusieurs mois »), informations pratiques, prérequis, structure réelle du dépôt, slides, lancement, stack et versions testées, architecture, runbook, nettoyage, ressources, licences et auteur.
- [ ] Vérifier qu'aucune commande de runbook ou URL de slides ne renvoie vers un fichier non créé. Distinguer clairement les ressources prévues des ressources existantes. Utiliser partout le nouveau repo et OpenBao pour la démo ; conserver la mention du REX initial Vault lorsque nécessaire pour être transparent.
- [ ] Ajouter les textes des licences et les attributions de tiers. Ne publier que les ressources de démo et les données fictives.
- [ ] Relecture de sécurité : vérifier diff, fichiers ignorés, historique (pas de credentials même dans un commit antérieur), archives, métadonnées des captures, export des connexions clients. Scanner les secrets ; si fuite, révoquer/rotater réellement la valeur avant publication, pas seulement la supprimer du commit.
- [ ] Exécuter le runbook depuis un clone frais (environnement de test autorisé) pour vérifier la reproductibilité, les dépendances, les instructions et les versions épinglées.
- [ ] Tagger une version de soutenance avec le build des slides et références exactes si souhaité. Ne pas pousser/committer automatiquement à distance sans accord.

## 18. Checklist globale et critères de fin

| Phase | Livrable | État |
|---|---|---|
| 0 | Inventaire, versions, architecture validée | **Terminée — validée par l'auteur et accès de reconnaissance nettoyé** |
| 1 | Lab dédié déployé et accessible en sécurité | À faire |
| 2 | PostgreSQL, données fictives, droits RO/RW | À faire |
| 3 | Database Secrets Engine et génération/révocation | À faire |
| 4 | Rotation du manager prouvée après reconnexion | À faire |
| 5 | TTL 5 s mesuré, rapport et choix de titre | À faire |
| 6 | Authentification et policies testées | À faire |
| 7 | DBeaver/IntelliJ validés, scripts et fichier token protégés | À faire |
| 8 | Matrice de robustesse et sécurité | À faire |
| 9 | Runbook reproductible et reset borné | À faire |
| 10 | Démos et slides préparées | À faire |
| 11 | Répétitions, plan B et checklist conférence | À faire |
| 12 | README, documentation, licences, publication | À faire |

Priorité absolue : faire les phases 0 à 5 et un premier test de compatibilité de chaque client (7A) avant d'investir trop de temps dans les slides. Poursuivre ensuite avec les policies et l'authentification complète, les cas limites et l'expérience développeur. Les phases peuvent être itérées : utiliser une policy/token test limité pour le POC de génération avant la configuration OIDC complète.

Le travail est terminé lorsque :

- [ ] Le lab Kubernetes est isolé et reproductible, sans impact sur les workloads personnels.
- [ ] Une identité non privilégiée peut demander un compte PostgreSQL temporaire et n'obtient que les droits adaptés.
- [ ] La connexion depuis les deux clients annoncés est prouvée, avec login initial manuel et token file privé.
- [ ] Le TTL standard et le TTL court, la révocation, la rotation du manager et les cas limites sont vérifiés.
- [ ] La valeur réelle du TTL 5 s et les délais de refus/suppression sont mesurés ; le scénario et le titre sont validés par l'auteur.
- [ ] Les scripts ne divulguent pas de secrets et fonctionnent depuis un clone frais avec la configuration requise.
- [ ] Le README reflète la réalité, le talk tient dans le temps imparti, les secours sont prêts, et les ressources sont publiables sous les licences retenues.

## 19. Références techniques (à vérifier contre les versions installées)

Documentation officielle OpenBao :

- https://openbao.org/docs/platform/k8s/ : déploiement Kubernetes
- https://openbao.org/docs/platform/k8s/helm/examples/standalone-tls/ : exemple Helm standalone avec TLS
- https://openbao.org/docs/secrets/databases/ : Database Secrets Engine
- https://openbao.org/docs/secrets/databases/postgresql/ : plugin PostgreSQL, création de rôles, validité et rotation
- https://openbao.org/docs/api/secret/databases/ : paramètres API des roles, connexion, rotation et TTL
- https://openbao.org/docs/concepts/lease/ : leases, renouvellement et révocation
- https://openbao.org/docs/auth/jwt/ : authentification JWT/OIDC et redirect URIs
- https://openbao.org/docs/commands/ : CLI et variables d'environnement
- https://openbao.org/docs/commands/token-helper/ : fichier token par défaut, `BAO_TOKEN_PATH` et token helper
- https://github.com/openbao/openbao : code source, inspecter le tag exact pour le calcul de `{{expiration}}` et le comportement de la révocation

PostgreSQL :

- https://www.postgresql.org/docs/current/sql-createrole.html : rôles et `VALID UNTIL`
- https://www.postgresql.org/docs/current/sql-droprole.html : suppression et dépendances
- https://www.postgresql.org/docs/current/auth-password.html : authentification par mot de passe
- https://www.postgresql.org/docs/current/ddl-priv.html : privileges
- https://www.postgresql.org/docs/current/monitoring-stats.html : observation des sessions

Clients et plugins à tester :

- https://github.com/premium-minds/dbeaver-vault : plugin DBeaver Vault, secrets dynamiques et token file
- https://github.com/premium-minds/datagrip-vault-plugin : plugin JetBrains DataGrip, secrets dynamiques et token file
- https://dbeaver.com/docs/dbeaver/Secret-Providers/ : secret providers et éditions concernées
- https://www.jetbrains.com/help/datagrip/ : outils de connexion PostgreSQL JetBrains

Présentation, infrastructure et licences :

- https://sli.dev/ : Slidev
- https://talos.dev/ : Talos Linux
- https://argo-cd.readthedocs.io/ : Argo CD
- https://docs.cilium.io/ : Cilium et NetworkPolicies
- https://creativecommons.org/licenses/by/4.0/ : CC BY 4.0 pour les supports
- https://www.apache.org/licenses/LICENSE-2.0 : Apache-2.0 pour le code

Les docs OpenBao et les plugins mentionnés ont été consultés pour préparer ce plan. Les paramètres et la compatibilité effective devront être vérifiés au moment de l'implémentation. Ce document ne constitue pas un test exécuté sur le cluster personnel, et l'expérience à 5 secondes n'a pas encore été réalisée.
