# AI Database Insights

An Oracle APEX application that lets users ask questions about a database in plain language, and doubles as a security lab for authentication and data-protection features. It has 28 pages plus 4 login pages, and the whole application is kept as text (APEXlang split export) and edited outside the APEX Builder.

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
```

## Installation

1. Import the application into an APEX workspace. The supporting-object install scripts create the schema objects and the demo data.
2. Create the web credential `credentials-for-groq` and enter your own API key for an OpenAI-compatible provider. No key is stored in this repository.
3. Before installing, replace the `CHANGE_ME_BEFORE_INSTALL` placeholders in `supporting-objects/install-scripts/demo-user.sql` and `lib-demo-data.sql` (viewer account) with passwords of your choice. Sign in with that demo user, then set up MFA on the *My MFA* page.
4. The ALTCHA HMAC key for the proof-of-work demo is generated randomly per installation (table `ai_app_secrets`, function `ai_app_secret`); the parsing schema needs `EXECUTE` on `DBMS_CRYPTO`. No key is stored in this repository.

## Status

There is no public live instance. This is a personal portfolio project, built and maintained by Armand Viktor Bozsik. Development was AI-assisted (Claude Code), and every change was reviewed by hand.
