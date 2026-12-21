# Plan POC simplifié — validation du talk

> Version publique assainie. Les valeurs entre `<...>` sont des placeholders à adapter. **Ce document est la référence courante pour le POC** ; les plans plus complets sont conservés pour une version finale éventuelle si le talk est retenu.
>
> Périmètre validé par l'auteur le 20 décembre 2026 : POC minimal, audit différé et mise à jour de cette PR. **Aucun apply ou installation sans accord séparé.**

## Objectif et périmètre

Prouver les mécanismes essentiels du talk avec le moins d'infrastructure possible :

- OpenBao standalone persistant hors dev mode et PostgreSQL dédié sur `<NODE_APP>` ;
- authentification `userpass` avec identités fictives et policies RO/RW minimales ;
- accès uniquement par `kubectl port-forward` local, sans DNS public ni route HAProxy/OIDC ;
- aucune sauvegarde, aucun cert-manager, aucune CA interne et aucun TLS dans les pods ;
- uniquement des `CiliumNetworkPolicy` `cilium.io/v2`, sans NetworkPolicy standard ;
- audit device et rotation de logs différés ;
- clés d'unseal et token root hors Git dans une enveloppe locale sécurisée, uniquement pour permettre les redémarrages du POC ;
- DBeaver CE et son plugin Premium Minds prioritaires ; IntelliJ et les slides finales hors POC.

## Architecture minimale

| Composant | Placement | Requests | Limits | Stockage |
|---|---|---:|---:|---:|
| OpenBao | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` |
| PostgreSQL | `<NODE_APP>` | `100m`, `128Mi` | `250m`, `256Mi` | données `1Gi` |
| **Total** | — | **`200m`, `256Mi`** | **`500m`, `512Mi`** | **`2Gi`** |

- OpenBao : chart `0.30.9`, image `quay.io/openbao/openbao:2.7.4@sha256:6e7c059d654591ae0bc342e9d86d7f8e8c63ecc3353d1b7ea9087da302969908`.
- PostgreSQL : image `postgres:18.7-trixie@sha256:5bf055c7e002b432aea71501b03b09c53097f68e4456a87529efb48637fae579`, StatefulSet mono-replica et Service ClusterIP.
- SCRAM sans TLS interne est une déviation acceptée pour ce POC jetable. PostgreSQL n'est jamais publié.
- Aucun namespace Authelia et aucun déploiement Authelia pendant ce POC.

## Flux conservés

1. Admin/Mac → `port-forward` vers les pods → OpenBao `8200` et PostgreSQL `5432`.
2. OpenBao → PostgreSQL `5432` en SCRAM interne sans TLS.
3. OpenBao → CoreDNS `53/UDP+TCP` pour résoudre PostgreSQL.
4. Kubelet/port-forward depuis l'hôte local du pod → OpenBao/PostgreSQL via l'entité Cilium `host`, à valider réellement.

Sont exclus : Traefik, HAProxy, DNS public, back-channel OIDC, accès Internet depuis les pods, flux génériques entre pods et publication PostgreSQL. PostgreSQL n'a aucune egress ajoutée.

## Étapes et portes de validation

### A. Figer le périmètre et l'identité

- Périmètre validé ; PR alignée sans publier les documents opérationnels privés. Revue/fusion par l'auteur restante.
- Préflight du nouveau token `talk-deployer` réussi ; tout renouvellement demande un accord séparé et la suppression des kubeconfigs après usage reste à planifier.
- Ne modifier ni HAProxy, ni CoreDNS, ni les routes OIDC.

### B. Simplifier les manifests et refaire les dry-runs

- OpenBao : audit désactivé, probes HTTP distinctes, security contexts explicites, ServiceAccount sans automount, resources et PVC `1Gi`.
- Cilium : quatre policies seulement — default-deny, ingress/egress OpenBao et ingress PostgreSQL. Aucun accès générique des pods ; le hook Helm de test n'est pas exécuté.
- PostgreSQL : labels `app: postgresql`, SCRAM sans `trust`, automount désactivé et deux clés de Secret explicites.
- Refaire `helm template`/`helm lint`, les server dry-runs et la revue des digests AMD64. **Aucun apply avant leur réussite et un accord séparé.**
- **État au 20 décembre 2026 :** préflight et trois server dry-runs réussis sans avertissement ; 20 ressources cibles revérifiées absentes après coup. Les quatre policies Cilium ont ensuite été appliquées avec accord à `20:34:49Z` ; aucun workload n'existait dans le namespace. Les installations restent soumises à des accords séparés.

### C. Installer et initialiser OpenBao

- Appliquer les policies puis installer avec `talk-deployer`, après accord explicite et sans `--wait` car la readiness attend l'initialisation. **Fait : policies appliquées à `20:34:49Z` et release OpenBao révision 1 installée à `20:40:20Z` ; pod Running sur `<NODE_APP>`, PVC Bound, zéro redémarrage.**
- Initialiser une seule fois via `port-forward pod/openbao-0`, conserver les secrets hors Git/log et créer un token opérateur dédié. **Fait : OpenBao initialisé, unsealed et Ready après accord 1/1, puis token `poc-operator` créé avec TTL 2h/max 4h après trois revues. Secrets et token dans `.opencode-secrets` en `0600`, ignorés par Git. Ne pas relancer les scripts ; reprise après coupure manuelle.**
- **Phase root terminée :** `database` et `userpass` activés, policies mission écrites et `poc-operator` mis à jour avec `list config/roles`. LIST vides réelles conformes à v2.7.4. Restent la configuration database par l'opérateur, les utilisateurs root, les tests de refus, la rotation du manager et les crédentials dynamiques/DBeaver.
- La liveness accepte `sealedcode=204&uninitcode=204` pour ne pas redémarrer le pod pendant l'initialisation/unseal ; la readiness conserve les codes d'échec.
- Vérifier pod prêt, unseal, santé HTTP locale, PVC sur `<NODE_APP>` et absence de ressources cluster-scoped inattendues.

### D. Déployer PostgreSQL et les données minimales

- Déployer après accord avec `app: postgresql`, SCRAM, PVC `1Gi`, Service ClusterIP et automount désactivé. **Fait après reprise approuvée du Secret avec saut de ligne : pod Ready sur `<NODE_APP>`, PVC Bound, `restartCount: 0` et validations SQL AMD64 en lecture seule réussies.**
- Créer hors Git le Secret `postgresql-bootstrap` avec exactement `postgres-password` et `manager-password`. Le second contient 64 caractères hexadécimaux minuscules. Ne jamais versionner ou afficher les valeurs. Monter `00-init.sh` en `0644` pour que l'entrypoint le source et que `unset` nettoie son environnement ; retirer ces variables du pod après initialisation/rotation. **Fait : Secret Opaque créé après second renouvellement et server dry-run, deux clés vérifiées sans afficher les valeurs, temporaires supprimés.**
- Créer `mission_demo`, le schéma `mission`, la table fictive `mission.agents`, les groupes NOLOGIN `mission_ro`/`mission_rw` et `bao_manager` sans superuser ni droits métier hérités.
- Tester les connexions et droits avant de configurer le secrets engine. **Fait sur le cluster : SCRAM, rôles, table, trois lignes, RO/RW et refus de lecture du manager validés sans écriture. Rotation du manager et retrait des variables de bootstrap restent à approuver séparément.**

### E. Prouver les mécanismes du talk

- Activer `database/`, configurer `postgresql-demo`, créer `readonly`, `readwrite` et un rôle court de test. **Fait : montages root activés et configuration/trois rôles écrits et relus par l'opérateur, TTL 3600/3600 et 30/60, sans credential générée ni rotation.**
- Vérifier génération unique, droits RO/RW, révocation manuelle et expiration naturelle avec un TTL de 30–60 s. **Readonly et readwrite validés : générations, logins SCRAM, droits RO/RW, unicité de deux credentials readwrite, transaction annulée, leases révoqués, rôles supprimés et anciens logins refusés. Expiration naturelle reste à tester.**
- Prouver la rotation de `bao_manager` : ancien mot de passe refusé, génération/révocation toujours fonctionnelles après reconnexion. **Fait avec rotation par défaut du plugin : ancien manager refusé, readonly généré/testé/révoqué et configuration sans `password`. Runtime appliqué ensuite : nouvel pod Ready avec même PVC, environnement sans secrets bootstrap et nouvelle génération/révocation validée.**
- Mesurer ensuite le rôle `mission-impossible` à 5 s, au minimum 10 essais si le titre « cinq secondes » est conservé. Documenter lease, `rolvaliduntil`, premier refus et suppression réelle sans truquer le résultat. **Préalable mesuré à 30 s : lease 30 s, rolvaliduntil restant 33.2 s au contrôle initial, premier refus et suppression à 30 s sans révocation manuelle. Série complète à 5 s documentée dans `docs/ttl-5s-results.md` : refus 5303–5976 ms et suppressions 5485–5902 ms, sans preuve d’un délai exact de 5,000 s.**

### F. Prouver DBeaver

- Créer les identités `userpass` et policies minimales, puis un token utilisateur non privilégié à durée bornée. **Fait côté OpenBao : `demo-ro`/`demo-rw` créés avec TTL 1h/max 4h, policies mission validées et tokens de test révoqués. Les logins et token files sur macOS restent à réaliser avec le runbook.**
- Configurer `~/.config/talk-openbao/token` en `0600` et le plugin avec l'URL loopback et le chemin dynamique exact.
- Réaliser le double-clic, `SELECT current_user, current_database()`, lecture RO et refus d'écriture, puis nouveau login après expiration du credential. **Fait : readonly/readwrite validés sur macOS, puis reconnexion `mission-impossible` avec identifiant différent après expiration, démontrant le renouvellement du credential par le plugin.**
- Consigner versions exactes, cache et limites de compatibilité OpenBao. Ne rien promettre pour IntelliJ. **Fait dans `docs/dbeaver-results.md` : versions, incidents Token File/token expiré, résultats RO/RW et analyse du cache documentés sans identifiants sensibles.**

## Critères de succès

- Credentials uniques et droits RO/RW effectifs.
- Révocation manuelle et expiration naturelle observées.
- Rotation du manager prouvée après reconnexion.
- Mesures réelles du TTL court et décision honnête sur le titre.
- Double-clic DBeaver prouvé avec token file privé, sans mot de passe SQL mémorisé.
- Aucun secret dans Git, les logs, les captures ou les échanges.

## Hors périmètre du POC

Authelia/OIDC, exposition publique HAProxy/DNS, cert-manager et TLS des pods, sauvegardes/restauration, rotation des audits, HA, IntelliJ, slides finales et industrialisation complète du runbook. Ces sujets seront réévalués seulement si le talk est retenu pour Devoxx ou Cloud Native Days France.
