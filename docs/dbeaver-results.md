# Résultats du test DBeaver sur macOS

## Versions

- CLI : OpenBao v2.7.4, commit `d4c90227aed1b223f313500d5aaccef7c39fdc3f`.
- Plugin déclaré par l'utilisateur : `DBeaver Vault 1.0.0.2--cNCT-67737735955C3G`.

## Incidents rencontrés et corrections

1. **`Vault token not defined`** : le champ Token File contenait `$HOME` littéral, que le plugin ne développe pas. Si le chemin personnalisé est absent, le plugin essaie `~/.vault-token` puis échoue. Correction : chemin absolu dans DBeaver.
2. **`lookup-self` HTTP 403** : le token utilisateur avait dépassé son TTL d'une heure. Correction : nouveau login `-no-print` dans un nouveau fichier, sans écraser l'ancien, puis mise à jour du chemin absolu DBeaver.

## Résultats fonctionnels

### Readonly

- Connexion réussie.
- `current_database = mission_demo`.
- `SELECT count(*) FROM mission.agents` = **3**.
- `INSERT` refusé pour droits insuffisants.

### Readwrite

- `SELECT` dans la transaction = **1**.
- Ligne de test après `ROLLBACK` = **0**.

### Cache et expiration `mission-impossible`

Séquence observée :

1. connexion initiale réussie ;
2. premier identifiant dynamique ;
3. attente de 5 s ;
4. erreur d'accès cohérente avec l'expiration du rôle ;
5. déconnexion/reconnexion ;
6. identifiant avec un **suffixe différent**.

**Interprétation :** la séquence démontre fonctionnellement que le plugin demande un nouveau credential dynamique après expiration au lieu de réutiliser l'ancien. Le suffixe seul n'est pas une preuve cryptographique, mais l'ensemble de la séquence est convergent. Les identifiants et leurs suffixes ne sont pas publiés.

## Limites

- Le test porte sur de nouvelles connexions. Il ne démontre pas la terminaison de sessions PostgreSQL déjà ouvertes.
- Les mesures TTL de `docs/ttl-5s-results.md` montrent une révocation autour de 5,3–6,0 s, pas une autodestruction à exactement 5,000 s. Le titre exact « cinq secondes » doit donc être accompagné de cette nuance ou reformulé « environ cinq secondes ». Aucun titre n'a été modifié.
- La vérification finale des rôles et le nettoyage des tokens utilisent des tokens sandbox qui devront être renouvelés s'ils ont expiré.
