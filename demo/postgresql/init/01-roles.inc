-- Le mot de passe est lu depuis la session libpq, jamais écrit dans ce fichier.
SELECT format(
  'CREATE ROLE bao_manager LOGIN CREATEROLE NOSUPERUSER NOCREATEDB NOREPLICATION NOBYPASSRLS PASSWORD %L',
  current_setting('manager.password')
) \gexec

CREATE ROLE mission_owner NOLOGIN;
CREATE ROLE mission_ro NOLOGIN;
CREATE ROLE mission_rw NOLOGIN;

-- bao_manager administre ces deux groupes sans hériter ni pouvoir endosser leurs droits métier.
GRANT mission_ro TO bao_manager WITH ADMIN OPTION, INHERIT FALSE, SET FALSE;
GRANT mission_rw TO bao_manager WITH ADMIN OPTION, INHERIT FALSE, SET FALSE;

CREATE DATABASE mission_demo OWNER mission_owner;

-- Les rôles dynamiques ne doivent pas rejoindre les autres bases de l'instance.
REVOKE CONNECT ON DATABASE postgres FROM PUBLIC;
REVOKE CONNECT ON DATABASE template1 FROM PUBLIC;
