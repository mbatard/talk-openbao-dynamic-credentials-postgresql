# Plan technique du talk OpenBao + PostgreSQL

> Auteur : Mikael Batard. Version publique assainie ; les valeurs entre `<...>` sont des placeholders.
>
> **Référence courante : `docs/poc-plan.md`.** Ce fichier présente le cadre du talk et les portes de validation. L'ancien cahier des charges complet est conservé dans l'historique Git et dans les documents privés.

## Vision du talk

- Titre de travail : **Ce mot de passe s'autodétruira dans cinq secondes. Bonne chance.** Le README conserve provisoirement une variante « 1 heure » ; le titre final dépendra des mesures réelles.
- Format envisagé : 45 minutes, en français, talk technique avec démonstrations et retour d'expérience.
- Sujet : remplacer des comptes PostgreSQL statiques par des credentials dynamiques OpenBao, avec droits minimaux, TTL, révocation et rotation du compte technique.
- Client prioritaire : DBeaver CE avec le plugin Premium Minds inventorié. IntelliJ n'est pas validé et ne doit pas être annoncé comme tel.
- Le scénario « cinq secondes » ne sera conservé que si au moins dix mesures reproductibles le démontrent honnêtement.

## Périmètre du POC validé

1. OpenBao standalone persistant et PostgreSQL mono-replica sur `<NODE_APP>`.
2. Authentification `userpass` avec identités fictives et policies minimales.
3. Accès exclusivement par `port-forward`, sans exposition publique.
4. Uniquement des `CiliumNetworkPolicy` `cilium.io/v2`.
5. Aucune sauvegarde, aucun Authelia/OIDC, aucun TLS dans les pods, aucun cert-manager et audit différé.
6. Preuves attendues : génération unique, droits RO/RW, révocation, expiration, rotation du manager et double-clic DBeaver.

Le détail, le budget et les critères de succès sont dans `docs/poc-plan.md` ; l'architecture courante est dans `docs/architecture.md`.

## Portes obligatoires

- Accord explicite pour chaque modification du cluster, Secret, token, `apply`, installation Helm, rotation, redémarrage, test de panne ou suppression.
- Images, charts, CLI et plugins épinglés ; architectures AMD64 vérifiées ; aucun `latest`.
- Server dry-run avant chaque application et identité namespacée à moindre privilège pour les scripts courants.
- Aucun token, mot de passe, kubeconfig ou clé privée dans Git, les logs, les captures ou les échanges.
- HTTPS public avec CA vérifiée pour toute version finale exposée ; jamais `insecure-skip-tls-verify` ni `BAO_SKIP_VERIFY`.

## Si le talk est retenu

Les sujets Authelia/OIDC, exposition HTTPS publique, sauvegardes/restauration, audit, haute disponibilité, IntelliJ et industrialisation seront réévalués dans un plan séparé. Ils ne font pas partie du POC actuel et aucune ancienne procédure historique ne doit être exécutée pour ce POC.

## Documents courants

- `docs/poc-plan.md` : périmètre et étapes ;
- `docs/architecture.md` : architecture minimale ;
- `docs/versions.md` : versions et digests ;
- `docs/validation.md` : résultats réels et limites ;
- `demo/` : manifests et scripts d'initialisation assainis.
