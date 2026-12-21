# Test DBeaver sur macOS — POC OpenBao PostgreSQL

> Runbook public assaini en préparation. **Ne pas exécuter tant que les utilisateurs et les tunnels ne sont pas validés.** Les mots de passe et tokens ne doivent jamais être collés dans un échange ou une capture.

## 1. Prérequis

- DBeaver CE 26.3.0 et plugin `premium-minds/dbeaver-vault` build `1.0.0.202612110155` déjà inventoriés.
- Fichiers `.opencode-secrets/demo-ro.password` et `.opencode-secrets/demo-rw.password` en `0600`, répertoire `.opencode-secrets` en `0700`, créés par le script utilisateurs après validation.
- CLI `bao` v2.7.4 pour l’architecture du Mac, vérifiée avec `uname -m` et le SHA-256 de l’asset GitHub correspondant.
- Deux sessions SSH restent ouvertes pendant tout le test. Elles lient uniquement le loopback du Mac ; aucun `sbx port publish`, aucun LoadBalancer/NodePort et aucun DNS public.

## 2. Ouvrir les tunnels depuis le Mac

Dans deux terminaux distincts :

```bash
ssh -o ExitOnForwardFailure=yes -L 18200:127.0.0.1:18200 \
  <USER>@<ADMIN_HOST> \
  'kubectl --context admin@talos -n talk-openbao port-forward --address 127.0.0.1 pod/openbao-0 18200:8200'
```

```bash
ssh -o ExitOnForwardFailure=yes -L 15432:127.0.0.1:15432 \
  <USER>@<ADMIN_HOST> \
  'kubectl --context admin@talos -n talk-openbao port-forward --address 127.0.0.1 pod/postgresql-0 15432:5432'
```

Le contexte admin reste sur l’hôte distant. Aucun kubeconfig admin n’est copié sur le Mac.

## 3. Installer/vérifier le CLI épinglé

Relever `uname -m`, puis utiliser uniquement l’asset `openbao_2.7.4_darwin_<arch>.tar.gz` correspondant. Empreintes de la release v2.7.4 :

- `darwin_arm64` : `b6eeaff4e61f884b497ce7eaf5324e9689747b93f5138dac9f53fdc915859791` ;
- `darwin_amd64` : `e2a123f91a24b9c068ad5709c3fc5f81b716190a7129b7ec3497a55fc746115e`.

Vérifier l’archive avec `shasum -a 256`, extraire `bao` dans `~/bin/bao` sans écraser un binaire existant, puis contrôler `~/bin/bao version` qui doit afficher `OpenBao v2.7.4`.

## 4. Créer les tokens utilisateur par login

```bash
install -d -m 700 "$HOME/.config/talk-openbao"

BAO_ADDR='http://127.0.0.1:18200' \
BAO_TOKEN_PATH="$HOME/.config/talk-openbao/token" \
  ~/bin/bao login -no-print -method=userpass username=demo-ro password=- \
  < .opencode-secrets/demo-ro.password

BAO_ADDR='http://127.0.0.1:18200' \
BAO_TOKEN_PATH="$HOME/.config/talk-openbao/token-rw" \
  ~/bin/bao login -no-print -method=userpass username=demo-rw password=- \
  < .opencode-secrets/demo-rw.password
```

Le mot de passe est lu par stdin, jamais passé en argument. Vérifier que `token` et `token-rw` sont en `0600` et que le répertoire est en `0700`. Ne pas utiliser `~/.vault-token`.

Contrôler les métadonnées sans afficher les tokens :

```bash
BAO_ADDR='http://127.0.0.1:18200' \
BAO_TOKEN="$(cat "$HOME/.config/talk-openbao/token")" \
  ~/bin/bao token lookup -format=json | jq '{policies: .data.policies, ttl: .data.ttl, explicit_max_ttl: .data.explicit_max_ttl}'
```

## 5. Configurer DBeaver

Créer une connexion PostgreSQL avec :

| Champ | Valeur |
|---|---|
| JDBC URL | `jdbc:postgresql://127.0.0.1:15432/mission_demo?sslmode=prefer` |
| Secret provider | **DBeaver Vault** |
| Secret | `database/creds/readonly` |
| Address | `http://127.0.0.1:18200` |
| Token File | `<HOME>/.config/talk-openbao/token` |
| SSL Certificate | Vide pour ce POC HTTP loopback |
| Namespace | Vide |
| Secret Type | **Dynamic role** |
| Username / Password JDBC | Laisser vides : le plugin les remplit dynamiquement |

Dans le champ **Token File**, saisissez le chemin absolu développé : `/Users/<USER>/.config/talk-openbao/token`, en remplaçant `<USER>` par votre nom d'utilisateur macOS et `<HOME>` par votre dossier personnel absolu. **N'entrez pas `$HOME` littéral : le plugin ne développe pas cette variable.** Pour readwrite, utilisez `<HOME>/.config/talk-openbao/token-rw` avec le même principe de chemin absolu.

Ne pas enregistrer de mot de passe SQL statique dans DBeaver.

## 6. Preuves à réaliser

1. **Double-clic readonly** : ouvrir la connexion, exécuter `SELECT current_user, current_database();` puis `SELECT count(*) FROM mission.agents;` qui doit retourner `3`. Tenter un `INSERT` et consigner son refus sans capturer l’identifiant dynamique.
2. **Readwrite** : remplacer Secret par `database/creds/readwrite` et Token File par `<HOME>/.config/talk-openbao/token-rw`. Exécuter `INSERT`/`UPDATE`/`SELECT` dans une transaction suivie de `ROLLBACK`, puis vérifier que la ligne de test n’existe plus.
3. **Cache et expiration** : avec `demo-rw`, utiliser `database/creds/mission-impossible` (TTL 5 s). Noter privément le comportement du plugin, fermer la connexion, attendre 6–10 s et tenter une nouvelle connexion. Ne pas présumer si le plugin renouvelle le credential ou échoue : consigner le résultat réel. Une session déjà ouverte peut survivre à `DROP ROLE` ; ce n’est pas une preuve que le cache est rafraîchi.
4. Relever les versions exactes, les messages d’erreur assainis et le comportement du cache. Ne capturer aucun token, mot de passe, identifiant dynamique ou lease ID.

## 7. Nettoyage ultérieur approuvé

Après accord seulement : révoquer les tokens avec `auth/token/revoke-self` en passant le token par environnement, fermer les tunnels, puis supprimer les token files et password files locaux. Ne rien supprimer pendant le test.
