**English** · [Magyar](README.hu.md)

# AI Database Insights

An Oracle APEX application that lets users ask questions about a database in plain language, and doubles as a security lab for authentication and data-protection features. It has 28 pages plus 4 login pages, and the whole application is kept as text (APEXlang split export) and edited outside the APEX Builder.

**Status:** personal portfolio project, developed since October 2026; there is no public live instance.

**Languages:** English (primary) and Hungarian, through the APEX translation repository. Switch with the *Magyar* / *English* link in the navigation bar or under the sign-in form; a new session starts in the browser's language. Limitation: the built-in APEX texts (for example the interactive report toolbar) stay English, because the local stack installs the English-only APEX distribution, and so do the free-text results that come from the database (generated answers, demo data).

## Quick start for reviewers

Everything runs locally in containers: Oracle AI Database 26ai Free, ORDS
and APEX 26.2. Requirements: Docker with Compose v2 (or Podman with
`podman compose`), bash, about 20 GB free disk, 4 GB RAM and internet access
for the first start. No Oracle account, SQLcl or Java is needed on the host.

```bash
git clone https://github.com/bozsikarmand/ai-db-insights.git
cd ai-db-insights
./run.sh up        # first run: pulls images, downloads APEX 26.2 and installs it (about 15-25 min)
./run.sh install   # LIB library, schemas, sample data, APEX workspace, app 104 (a few minutes)
./run.sh test      # 30 PL/SQL checks: Ask-the-Data guardrails and the LIB parts the app uses
./run.sh demo      # prints the demo logins (and reloads missing sample data)
```

During `install`, `loadjava` prints "Failures occurred during processing" with
`SubstituteLogger` lines for `slf4j-api-1.7.36.jar`. This is expected: the logging
classes it cannot resolve are not used, `lib_crypto` compiles VALID, and the Argon2
checks in `./run.sh test` pass.

`make up install test demo` does the same. Then open
http://localhost:8192/ords/r/central/ai-db-insights/ and sign in as
`demo@ai-db-insights.dev` (admin role) or `viewer@ai-db-insights.dev`; the
password is `DEMO_PASSWORD` in `.env`.

- **Passwords** are generated into `.env` on the first run (template:
  `.env.example`) and replace the `CHANGE_ME_BEFORE_INSTALL` placeholders of
  the demo users at install time. App Builder:
  http://localhost:8192/ords/apex, workspace `CENTRAL`, user
  `CENTRAL_ADMIN`, password `APEX_ADMIN_PASSWORD`.
- **MFA:** sign-in works without it; set it up on the *My MFA* page with any
  TOTP app to try the second factor.
- **LLM key (optional):** put a Groq key into `GROQ_API_KEY` in `.env` and
  rerun `./run.sh install`. Without it, Ask the Data runs the deterministic
  keyword fallback and the page says so.
- **What the installer does:** the `LIB` package library is vendored in
  [`db/lib/`](db/lib/README.md) (migrations as SYS, Java class for Argon2 via
  `loadjava`, packages into `CENTRAL`); [`db/sample-datasets.sql`](db/sample-datasets.sql)
  creates the retail and project demo tables with synthetic data; the app
  import runs the supporting objects (app tables, demo users, ALTCHA key);
  [`db/translations/hu.sql`](db/translations/hu.sql) seeds, fills and publishes
  the Hungarian translation (app 1041);
  network ACLs are granted for api.groq.com, api.pwnedpasswords.com and
  router.project-osrm.org.
- **Ports** (127.0.0.1 only): database 1532 (`localhost:1532/FREEPDB1`), ORDS
  8192; change them in `.env`. `./run.sh down` stops the containers,
  `./run.sh clean` also deletes the volumes; `./run.sh status` and `./run.sh sql` show the state and open a SQLcl session.
- **Versions:** the APEXlang export needs APEX 26.2. The ORDS image does not
  contain APEX, so the compose file downloads `apex_26.2_en.zip` from
  oracle.com and ORDS installs it on its first start. The SQLcl in the ORDS
  image (26.1) cannot import 26.2 APEXlang, so SQLcl 26.3 is downloaded too.

## Features

### Ask the Data – natural language to SQL, with guardrails
A user types a question such as "total revenue per store". The app turns it into SQL with an LLM, runs it, shows the first 50 rows and gives a one-sentence answer.

The model is never trusted blindly. Every generated statement passes through layered checks in the `ai_query_util` PL/SQL package:

1. **Intent guard**: questions that ask for destructive actions (delete, drop, truncate…) never reach the model.
2. **Constrained prompt**: the model only sees the documented schema and the rules (SELECT only, documented join keys, `FETCH FIRST 50 ROWS ONLY`, one statement).
3. **Safety check**: the output must start with `SELECT` and must not contain DML, DDL or grant keywords.
4. **Row limit**: a `FETCH FIRST` clause is enforced on the query.
5. **Parse check**: the statement is parsed with `DBMS_SQL` before it runs.
6. **Fallback**: if the model is unreachable or any check fails, a deterministic keyword search runs instead, and the UI shows which path produced the result.

Each question is logged and can be reviewed on the *Question history* page.

### Data exploration
Explore, Customers, Customer orders, Projects, Orders calendar and Smart filters pages work over a demo retail dataset (customers, stores, products, orders).

### Security lab
- Multi-factor authentication (TOTP), with a fresh second factor required on every new sign-in
- Recovery-code login
- Password tools (incl. Argon2 hashing) and a strong-password generator with precise change-password diagnostics
- Encryption demo (`DBMS_CRYPTO`), breach check and a proof-of-work demo
- Proof-of-work CAPTCHA on the login page: the [apex-altcha-plugin](https://github.com/bozsikarmand/apex-altcha-plugin) item plug-in, with replay protection (table `altcha_used`, purged daily)
- Access control, audit explorer and event log
- Per-user profile, theme and MFA settings

### Operations module: animal transport coordination
- Helper self-registration with a verification gate
- Animal registry, transport dispatch and transport lifecycle
- Route planner that chains registered helpers' routes and snaps them to real roads with OSRM

## Tech stack

| Layer | Technology |
|---|---|
| Application | Oracle APEX (APEXlang `.apx` split export), Universal Theme |
| Database | Oracle Database: PL/SQL packages, `DBMS_SQL`, `DBMS_CRYPTO` |
| LLM | `APEX_AI.GENERATE` through an OpenAI-compatible generative AI service (Groq, `openai/gpt-oss-120b`) |
| Maps / routing | OSRM |

## Repository layout

```
application.apx                 app-level settings, processes (e.g. MFA enforcement)
pages/                          one file per page (p00001-home … p09999-login)
shared-components/              lists, LOVs, breadcrumbs, theme, static files
workspace-components/           generative AI service + credential definitions (no secret values)
supporting-objects/             install scripts (tables, packages, demo data) and deinstall script
deployments/default.json        deployment settings
db/lib/                         vendored LIB package library (auth, MFA, RBAC, logging)
db/sample-datasets.sql          retail and project demo tables with synthetic data
db/translations/hu.sql          Hungarian translation: seed, fill and publish (run after each import)
tests/run_tests.sql             PL/SQL tests (no utPLSQL needed)
docker/, docker-compose.yml     local container stack; run.sh / Makefile drive it
```

## Installation into an existing APEX instance

1. Install the LIB library from `db/lib/` (see its README) into the parsing schema, and run `db/sample-datasets.sql` there.
2. Replace the `CHANGE_ME_BEFORE_INSTALL` placeholders in `supporting-objects/install-scripts/demo-user.sql` and `lib-demo-data.sql` with passwords of your choice, then import the application (`apex import` with SQLcl 26.3 or later). The supporting-object install scripts create the app tables and demo data.
3. Optionally store your own key for an OpenAI-compatible provider in the web credential `credentials-for-groq` (value `Bearer <key>`). No key is stored in this repository.
4. The ALTCHA HMAC key for the proof-of-work demo is generated randomly per installation (table `ai_app_secrets`, function `ai_app_secret`); the parsing schema needs `EXECUTE` on `DBMS_CRYPTO`.
5. For the Hungarian UI run `db/translations/hu.sql` as the parsing schema after every import. It maps `hu` to app ID 1041 (primary ID × 10 + 1), seeds the repository, fills it and publishes the translated app. Whole strings (labels, headings, help texts) are matched exactly; in JavaScript, PL/SQL and SQL sources only the quoted message texts are replaced, so a string that changes later simply stays English.

## Tests

`tests/run_tests.sql` runs 30 checks with a small `ok()` helper, without utPLSQL: the intent guard, the safety, row-limit and parse checks of `ai_query_util`, the keyword fallback (one statement, at most 50 rows, HTML-escaped cells), Argon2 and HMAC-SHA256 in the LIB library, the demo users and that no schema object is invalid. `./run.sh test` runs it in the container stack. The repository has no CI configuration.

## Licence and author

The repository has no licence file. Built and maintained by Armand Viktor Bozsik. Development was AI-assisted (Claude Code), and every change was reviewed by hand.
