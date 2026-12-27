# The boot order, the router, and how an extension is loaded

The host is the thin app round the core: it gives a repo, an endpoint, a router and a config, and loads the extensions. How an extension
is made to be loaded: `mishka_cms_core/docs/agents/extension-wiring.md`.

## How an extension joins

1. Its line in `mix.exs`, `mishka_dep(:mishka_blog, "~> …")`. `mishka_dep` takes the checkout under `__extensions/` when there is one, else
   Hex; `MISHKA_DEPS=hex` always takes Hex, as CI does.
2. Its web module in `config :mishka_cms_core, extensions: [...]`. `extension_routes/1` in the router mounts its `Routes`.
3. Its domain in `config :mishka_cms, ash_domains: [...]`, when it has resources; then the migrations ([ash.md](ash.md)).
4. Its hooks, when it has browser code, in `assets/js/app.js`.
5. Its body parser in `config :mishka_cms, body_parsers: [...]`, when it reads the bodies of its own addresses itself: the endpoint asks it
   before the JSON parser, which reads up to 8 MB and answers a body that is not JSON with a plain 400.
6. Its plugin on `"agent:actions"`, when it has resources: it declares each action for agents or skips it with a reason.
   `test/mishka_cms/agent_actions_test.exs` names a domain or an action that is left out, so an extension joins with that test green.

Two pages of the host have no action to give an agent: the install wizard runs once, before anybody has an account, and Oban Web is a
library's page, open to a master alone.

Everything else it brings itself, by its own application: menu entries, settings, widgets, install, events. An extension that ships
with the CMS is in all these places. One linked for development is there only in the local copy: those lines are never committed.

No code in `lib/` names an extension. A test that needs two of them at once lives here (`test/mishka_cms/`), and finds their files with
`MishkaCms.Test.Packages`.

## The boot order

`MishkaCms.Application`, held by `test/mishka_cms/application_test.exs`:

1. telemetry, the repo, the cluster, Oban;
2. the core's `:caches`;
3. the endpoint;
4. the core's `:engine`, the subscriptions of GraphQL and the sign-in supervisor;
5. the core's `:boot`, which compiles the sites.

Each step uses only what stands before it.

## The router

| Address | Pipeline | What answers |
|---|---|---|
| `/install` | `:installer` | the install wizard; `InstallGate` sends every request here until there is a master and a site |
| `/admin/dashboard/…` | `:browser`, behind sign-in and a dashboard permission | the pages of the extensions, `extension_routes(:admin)` and `extension_routes(:admin_standalone)` |
| `/api/json`, `/gql` | `:api`, `:graphql` | JSON:API and GraphQL; the site by its host, the person by the token |
| an address of an extension | `:extension_api` or `:browser` | `extension_routes(:api)`, `extension_routes(:public)` |
| `/_preview/…` | `:browser` | a draft, by its private link |
| `/oban` | `:browser`, `:oban_admin` | Oban Web, for a master who is a full dashboard admin |
| everything else | `:browser` | `MishkaCmsWeb.RuntimeLive`, the pages of the site ([visitor-pages.md](visitor-pages.md)) |

- The order of the plugs is a rule: the site is found before the person is loaded, the person is confirmed for that site, and the
  offline gate comes after both. A new plug says in a comment why it stands where it does.
- A new address is put above the last scope, which takes every path that is left.
- Security headers are `config/` and the core's `SecurityHeaders`; a new source of a script, a style or a frame is added there, never by
  hand in a page.

## Keys and configuration

A key of the installation comes from the environment and is read in `config/runtime.exs` (`SECRET_KEY_BASE`, `TOKEN_SIGNING_SECRET`,
`CODE_SIGNING_KEY`, `DATABASE_URL` and the like). A key of one site is a `:secret` setting of the core. None is in a file of the repo, and
`config :phoenix, :filter_parameters` keeps them out of the log; `MishkaCmsWeb.RequestLog` keeps the address of a private link out of it.
