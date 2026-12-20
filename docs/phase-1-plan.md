# Phase 1 du POC — référence courante

> **Le périmètre complexe initialement proposé n'est plus le plan courant.** Pour valider le talk avant les CFP, l'auteur a validé le POC minimal décrit dans **`docs/poc-plan.md`**.

Le POC retient :

- OpenBao et PostgreSQL mono-replica sur `<NODE_APP>` ;
- `userpass` et accès exclusivement par `port-forward` ;
- CiliumNetworkPolicies minimales ;
- aucune sauvegarde, aucun Authelia/OIDC, aucune route publique, aucun TLS dans les pods et aucun cert-manager ;
- audit différé et DBeaver prioritaire.

Les anciens plans Authelia, HAProxy, sauvegarde et exposition HTTPS publique sont conservés uniquement dans l'historique Git et dans les documents privés pour une version finale éventuelle. Ils ne doivent pas être exécutés pour ce POC.

## Portes de validation

1. Revue locale des manifests et digests AMD64.
2. Server dry-runs des versions révisées.
3. Accord séparé pour chaque Secret, `apply`, installation Helm, initialisation, rotation, redémarrage ou suppression.
4. Preuves des credentials dynamiques, droits RO/RW, révocation, expiration, rotation du manager et double-clic DBeaver.

**OpenBao et PostgreSQL sont installés et Ready ; `database` et `userpass` sont activés et `postgresql-demo` est configuré ; Authelia n'est pas installé.** Les résultats nouveaux sont les rendus Helm/YAML locaux, le test PostgreSQL jetable, trois server dry-runs sans persistance, l'application approuvée des policies Cilium, l'installation/initialisation OpenBao, la phase root et les LIST vides réelles, documentés dans `docs/validation.md`. La configuration database et la création des utilisateurs restent soumises à accords séparés.
