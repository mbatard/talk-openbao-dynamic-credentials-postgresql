# OpenBao — dossier de revue du POC

> Version publique assainie. Remplacer `<NODE_APP>` après revue. **Ne pas appliquer sans validation explicite séparée.** La référence est `docs/poc-plan.md`.

## Fichiers

- `values.yaml` : chart officiel OpenBao `0.30.9`, application `2.7.4`.
- `../network-policies/cilium-talk-openbao.yaml` : quatre `CiliumNetworkPolicy` v2.
- `../postgresql/` : StatefulSet, Service ClusterIP et initialisation PostgreSQL.
- `../access/deploy-rbac.yaml` : identité namespacée proposée, sans cluster-admin.

## Choix intégrés

- Standalone PebbleDB mono-replica sur `<NODE_APP>`, sans mode dev ni HA.
- Image OpenBao `2.7.4` épinglée par digest multi-architecture ; digest AMD64 dans `docs/versions.md`.
- Requests `100m/128Mi`, limits `250m/256Mi`, PVC données `1Gi` en `local-path`, retention `Retain`.
- Audit désactivé : aucun PVC audit. Injector, CSI, snapshot agent, authDelegator et serviceDiscovery désactivés.
- Services ClusterIP uniquement, aucun Ingress, Gateway, NodePort ou LoadBalancer.
- HTTP sans TLS dans le pod, accessible seulement par port-forward et flux Cilium. Le listener ne peut pas être lié à loopback sans casser le port-forward. Aucun `BAO_SKIP_VERIFY`.
- ServiceAccount dédié sans automount ; seccomp, UID/GID non root et capacités retirées explicites.

## Sondes et initialisation

- Readiness : `/v1/sys/health?standbyok=true`, avec codes d'échec tant que le pod est non initialisé ou scellé.
- Liveness : `/v1/sys/health?standbyok=true&sealedcode=204&uninitcode=204`, pour ne pas redémarrer le pod pendant l'initialisation/unseal manuel.
- Installation sans `--wait`, puis `kubectl port-forward pod/openbao-0`. Ne pas utiliser le Service avant que le pod soit prêt.
- Le hook `openbao-server-test` est rendu mais n'est pas exécuté. Les tests utilisent le CLI local et le port-forward.

## Cilium minimal

1. Default-deny ingress/egress sur tout le namespace.
2. OpenBao ingress depuis l'entité `host` locale vers `8200/TCP`.
3. OpenBao egress vers CoreDNS `53/UDP+TCP` et PostgreSQL `5432/TCP` seulement.
4. PostgreSQL ingress depuis OpenBao et l'entité `host` locale vers `5432/TCP`.

Aucune règle générique ne donne aux pods un accès à OpenBao. PostgreSQL n'a aucune egress ajoutée. Le comportement réel de `fromEntities: host` avec kubelet/port-forward reste à tester après déploiement.

## Résultat du rendu local

`helm lint` et `helm template` réussissent avec Helm `v3.22.2`. Le rendu contient un ServiceAccount sans automount, un ConfigMap, trois Services ClusterIP, un StatefulSet avec un seul PVC `data` et le hook de test non exécuté.

Aucun ClusterRole, ClusterRoleBinding, MutatingWebhookConfiguration, NodePort, LoadBalancer, PVC audit ou motif `skip-verify`/`SKIP_VERIFY` n'apparaît.

```bash
helm pull oci://ghcr.io/openbao/charts/openbao \
  --version 0.30.9 --destination /tmp/opencode

helm lint /tmp/opencode/openbao-0.30.9.tgz \
  --namespace talk-openbao \
  --values demo/kubernetes/openbao/values.yaml

helm template openbao oci://ghcr.io/openbao/charts/openbao \
  --version 0.30.9 --namespace talk-openbao \
  --values demo/kubernetes/openbao/values.yaml
```

## Portes avant installation

- **Server dry-runs réussis sans avertissement** avec l'identité namespacée sur les policies, le rendu OpenBao complet et PostgreSQL ; 20 ressources cibles revérifiées absentes après coup.
- Préflight du nouveau token réussi : contexte, CA, API, expiration et autorisations minimales vérifiés sans afficher le token. Suppression des kubeconfigs après usage à planifier.
- Aucune modification HAProxy, CoreDNS, DNS public, OIDC ou cert-manager pour ce POC.

Les scripts PostgreSQL ont réussi leur test local complet en ARM64, avec les limites documentées dans `docs/validation.md`. **OpenBao est installé en révision 1, initialisé et unsealed avec accord 1/1 : pod Ready sur `<NODE_APP>`, PVC Bound et zéro redémarrage. Les secrets sont dans `.opencode-secrets/openbao-init.json` en `0600`, ignoré par Git. Readiness HTTP 200 et port-forward Cilium host validés. Aucun token opérateur et aucune installation PostgreSQL n'ont été créés.**
