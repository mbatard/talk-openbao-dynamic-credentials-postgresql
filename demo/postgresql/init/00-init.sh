#!/bin/bash
set -Eeuo pipefail

: "${MANAGER_PASSWORD:?MANAGER_PASSWORD est requis pour bao_manager}"

# Format généré avec `openssl rand -hex 32` : 64 caractères hexadécimaux.
# Cette contrainte évite toute interprétation du mot de passe par PGOPTIONS.
if [[ ! "$MANAGER_PASSWORD" =~ ^[0-9a-f]{64}$ ]]; then
  echo "MANAGER_PASSWORD doit contenir exactement 64 caractères hexadécimaux minuscules." >&2
  exit 1
fi

# Transmis à libpq par environnement, jamais dans les arguments de processus.
export PGOPTIONS="-c manager.password=${MANAGER_PASSWORD}"

psql --no-psqlrc --set=ON_ERROR_STOP=1 --dbname=postgres --file=/docker-entrypoint-initdb.d/01-roles.inc
psql --no-psqlrc --set=ON_ERROR_STOP=1 --dbname=postgres --file=/docker-entrypoint-initdb.d/02-mission.inc

unset MANAGER_PASSWORD PGOPTIONS
