# Mesures `mission-impossible` à 5 s — série complète du 21 décembre 2026

## Configuration et méthode

- OpenBao v2.7.4, plugin PostgreSQL et PostgreSQL 18.7.
- Rôle `mission-impossible` : `default_ttl = 5s`, `max_ttl = 5s`, statements inchangés.
- Dix générations indépendantes avec le token `poc-operator` renouvelé.
- Login initial obligatoire et lecture des trois lignes pour chaque essai.
- Aucun `lease revoke` manuel pendant la série.
- Premiers refus de **nouveaux** logins et comptage du rôle dans `pg_roles`, avec échéance de 15 s par essai.
- Origine des durées : début de la requête de génération. Les polls et la création des processus de test ajoutent de la latence.

## Résultats bruts

| Essai | Lease (s) | `rolvaliduntil` restant initial (s) | Premier refus (ms) | Rôle supprimé (ms) |
|---:|---:|---:|---:|---:|
| 1 | 5 | 8.3 | 5377 | 5650 |
| 2 | 5 | 8.7 | 5450 | 5744 |
| 3 | 5 | 8.9 | 5325 | 5630 |
| 4 | 5 | 8.0 | 5639 | 5902 |
| 5 | 5 | 8.4 | 5412 | 5682 |
| 6 | 5 | 8.7 | 5481 | 5861 |
| 7 | 5 | 8.8 | 5493 | 5765 |
| 8 | 5 | 9.1 | 5976 | 5485 |
| 9 | 5 | 9.1 | 5327 | 5621 |
| 10 | 5 | 8.5 | 5303 | 5634 |

## Synthèse

- Premier refus : **min 5303 ms, max 5976 ms, moyenne 5478,3 ms**.
- Suppression du rôle : **min 5485 ms, max 5902 ms, moyenne 5697,4 ms**.
- `rolvaliduntil` restant initial : **min 8.0 s, max 9.1 s, moyenne 8.65 s**.
- Les 10 logins initiaux ont réussi. Aucun rôle dynamique ne subsiste après la série et les trois lignes fictives sont intactes.

## Limites d’interprétation

- Le code v2.7.4 ajoute **5 s** à `VALID UNTIL` pour éviter une expiration PostgreSQL avant le lease OpenBao. Les valeurs initiales restantes sont donc cohérentes avec un TTL de 5 s, cette marge et le temps écoulé avant la mesure.
- Les timestamps de refus et de suppression viennent de polls indépendants. À l’essai 8, la suppression est horodatée avant le premier refus mesuré : l’ordre fin entre les deux événements n’est donc pas prouvé par ce dispositif.
- Les durées mesurent la révocation du lease et les nouveaux logins, pas la terminaison de sessions PostgreSQL déjà établies. `DROP ROLE` ne ferme pas ces sessions.
- Une série préliminaire distincte a produit quatre mesures puis un échec de login initial à l’essai 5. Elle n’est **pas combinée** avec la présente série complète.

## Conséquence pour le titre

Les mesures montrent une révocation autour de **5,3 à 6,0 s**, pas une autodestruction à exactement **5,000 s**. Elles ne prouvent pas non plus que `VALID UNTIL` expire à 5 s : sa valeur initiale restante était de 8,0 à 9,1 s. Conserver le titre exact « cinq secondes » nécessite une explication explicite de ces écarts ; une formulation « environ cinq secondes » serait plus fidèle. **Aucun titre ou abstract n’a été modifié.**
