# Opérateur limité au POC OpenBao + PostgreSQL.
# Aucun sudo, aucune administration userpass/policies/tokens et aucun accès root.

path "database/config/postgresql-demo" {
  capabilities = ["create", "read", "update"]
}

path "database/rotate-root/postgresql-demo" {
  capabilities = ["create", "update"]
}

path "database/roles/readonly" {
  capabilities = ["create", "read", "update"]
}

path "database/roles/readwrite" {
  capabilities = ["create", "read", "update"]
}

path "database/roles/mission-impossible" {
  capabilities = ["create", "read", "update"]
}

# Listing des seuls noms pour le préflight, sans lecture des valeurs.
path "database/config" {
  capabilities = ["list"]
}

path "database/roles" {
  capabilities = ["list"]
}

# Générer des credentials est un GET : read suffit.
path "database/creds/readonly" {
  capabilities = ["read"]
}

path "database/creds/readwrite" {
  capabilities = ["read"]
}

path "database/creds/mission-impossible" {
  capabilities = ["read"]
}

# Renouvellement limité aux leases des trois rôles du POC.
path "sys/leases/renew" {
  capabilities = ["create", "update"]
  allowed_parameters = {
    "lease_id" = [
      "database/creds/readonly/*",
      "database/creds/readwrite/*",
      "database/creds/mission-impossible/*"
    ]
    "increment" = []
  }
}

# Révocation par lease ID dans le chemin, sans revoke-prefix/revoke-force.
path "sys/leases/revoke/database/creds/readonly/*" {
  capabilities = ["create", "update"]
  allowed_parameters = {
    "sync" = [true, false]
  }
}

path "sys/leases/revoke/database/creds/readwrite/*" {
  capabilities = ["create", "update"]
  allowed_parameters = {
    "sync" = [true, false]
  }
}

path "sys/leases/revoke/database/creds/mission-impossible/*" {
  capabilities = ["create", "update"]
  allowed_parameters = {
    "sync" = [true, false]
  }
}

# sys/leases/lookup exige sudo : il reste réservé à une approbation root.
