# LIB package library (vendored)

The app's authentication, MFA, RBAC, password tools, settings, email
templates and audit logging come from this PL/SQL library. It is copied here
so the app installs from this repository alone.

## Origin

Copied from the same author's public repository
[homelab-orchestrator](https://gitlab.com/bozsikarmand/homelab-orchestrator),
path `packages/services/apex/terraform/modules/provisioner-db/scripts/sql/`,
commit `52530a9`. Same author, no separate licence file in either repository.

What was copied and what was left out:

| Here | Source | Notes |
|---|---|---|
| `migration/` | `migration/` | all files except `05_migrate_data.sql` (one-off data move of the original environment) |
| `pkgs/` | `pkgs/` | all packages; the default sender in `lib_email_pkg.pkb` changed to `noreply@example.com` |
| `java/lib_crypto.java` | `java/lib_crypto.java` | Argon2id hashing via password4j 1.8.4 (+ slf4j 1.7.36, see docker/loadjava.sh) |
| - | `ai/`, `nexus/`, `ut/`, `update-apex-smtp.sql`, other `java/` classes | not used by this app |

## Layout in the database

- `LIB` - library tables (users, roles, permissions, tenants, MFA, tokens, ...)
- `LIB_LOG` - audit/log tables, filled by triggers on the `LIB` tables
- `CENTRAL` - the APEX parsing schema: packages, Java classes, views and
  synonyms to the `LIB`/`LIB_LOG` tables

## Installation

`./run.sh install` (see the main README) does this:

1. `docker/lib_migrations.sh` runs `migration/*.sql` as SYS in version order
   with the substitution variables `&workspace_schema` (`CENTRAL`),
   `&container_name` (`FREEPDB1`), `&workspace_password`, `&lib_password`
   and `&lib_log_password` (passwords from `.env`). Applied files are
   recorded in `SYSTEM.LIB_MIGRATIONS`, so reruns only apply new files.
   Migration `42_*` reads APEX views, so APEX must be installed first.
2. `docker/loadjava.sh` downloads the pinned jars from Maven Central, checks
   their SHA-256 and loads them and `java/lib_crypto.java` into `CENTRAL`
   with `loadjava` (inside the database container).
3. `docker/install.sh app` compiles `pkgs/*.pks` and `pkgs/*.pkb` into
   `CENTRAL`.
