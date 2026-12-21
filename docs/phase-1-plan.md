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

**OpenBao et PostgreSQL sont installés et Ready ; `database` et `userpass` sont activés, `postgresql-demo` est configuré, le manager a tourné et le runtime ne contient plus les secrets bootstrap ; Authelia n'est pas installé.** Les résultats nouveaux incluent les tests readonly/readwrite, l'unicité, l'expiration 30 s, la série complète 5 s dans `docs/ttl-5s-results.md`, la rotation du manager et le runtime validé, documentés dans `docs/validation.md`. Les utilisateurs `demo-ro`/`demo-rw` sont créés et le test DBeaver macOS est validé, y compris le renouvellement du credential après expiration, documenté dans `docs/dbeaver-results.md`. Restent la fermeture des tunnels, la décision sur le titre et le nettoyage approuvé des secrets/tokens.
