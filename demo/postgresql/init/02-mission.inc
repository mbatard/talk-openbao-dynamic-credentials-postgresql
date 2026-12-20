\connect mission_demo

CREATE SCHEMA mission AUTHORIZATION mission_owner;

CREATE TABLE mission.agents (
  id integer PRIMARY KEY,
  call_sign text NOT NULL,
  clearance text NOT NULL
);

ALTER TABLE mission.agents OWNER TO mission_owner;

INSERT INTO mission.agents (id, call_sign, clearance) VALUES
  (1, 'Fox', 'top-secret'),
  (2, 'Newton', 'confidentiel'),
  (3, 'Apollo', 'interne');

-- Durcissement limité à cette instance jetable du POC.
REVOKE CONNECT ON DATABASE mission_demo FROM PUBLIC;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE CREATE ON SCHEMA mission FROM PUBLIC;

GRANT CONNECT ON DATABASE mission_demo TO mission_ro, mission_rw, bao_manager;
GRANT USAGE ON SCHEMA mission TO mission_ro, mission_rw;

GRANT SELECT ON TABLE mission.agents TO mission_ro;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE mission.agents TO mission_rw;

-- Droits des futurs objets créés par le propriétaire stable, jamais par les rôles dynamiques.
ALTER DEFAULT PRIVILEGES FOR ROLE mission_owner IN SCHEMA mission
  GRANT SELECT ON TABLES TO mission_ro;
ALTER DEFAULT PRIVILEGES FOR ROLE mission_owner IN SCHEMA mission
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO mission_rw;
