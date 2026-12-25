# Ash in the host

The host has no resource, no domain and no action. They are the core's and the extensions'. How a resource, a policy, a job or a signal is
written: `mishka_cms_core/docs/agents/ash.md` and the `mishka-code-design` skill, `references/ash.md`.

What is here is what Ash runs on:

| Part | Where |
|---|---|
| the repo | `lib/mishka_cms/repo.ex`: `MishkaCms.Repo`, PostgreSQL 16.9 or newer (`min_pg_version/0`), the database extensions the installed packages ask for |
| the domains | `config :mishka_cms, ash_domains:` in `config/config.exs`. Migrations, both APIs and the Activity log follow this list |
| the settings of Ash | `config :ash`, `:ash_json_api`, `:ash_graphql` in `config/config.exs`: they hold for every extension, so a change here is a change for all |
| the signals | the `:ash_signals` compiler in `mix.exs` finds every listener across the extensions, once per build |
| the queues | `config :mishka_cms, Oban`; `MishkaCms.Application` adds those of the extensions and the AshOban triggers |
| the APIs | `MishkaCmsWeb.AshJsonApiRouter` on `/api/json`, `MishkaCmsWeb.GraphqlSchema` on `/gql`, both from the domains |

## Migrations and snapshots

**Migrations and resource snapshots are made and changed only by `mix ash.codegen <name>`, never by hand**: no file in
`priv/repo/migrations/` or `priv/resource_snapshots/` is written, edited or deleted. Both are out of git, because they follow the
extensions a copy loads and so belong to that copy.

- A fresh clone or worktree: `.github/scripts/generate_migrations.sh <name>` writes Oban's tables and runs `mix ash.codegen`. CI, the
  image and the release call the same script.
- After an extension changed a resource, the server answers with `PendingCodegen`: `mix ash.codegen <what_changed>`, then
  `mix ash.migrate`.
- `mix dev_reset` drops and remakes the database of `DB_NAME` with its migrations. Never on a database somebody uses.
- A generated one that looks wrong is put right in the resource, in its own repo.

## What must stay true

- The host never reads a site's rows on its own terms: it asks the core, with the site of the request and the visitor as the actor.
- A new setting of Ash is tried with every extension's tests, since it changes their actions too.
- A row a plug needs on every visit comes from the caches of the core, not from a query.
