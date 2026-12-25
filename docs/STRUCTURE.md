# The map: our repos, and where a file goes

Two questions: **which repo** holds the thing, and **which folder** of this one. Read it before you add a file, a folder or a
dependency, and before you write something another repo may have already.

## The repos

All on `https://github.com/mishka-group/<name>`. To read one: a sibling checkout (`../<name>`) first, then `deps/<name>`, then GitHub.

| Repo | What it is for | Go there when |
|---|---|---|
| **The CMS** | | |
| `mishka_cms` | the Phoenix app that people run: config, installed extensions, demo image, the shared CI workflows | wiring an extension in, CI |
| `mishka_cms_core` | the engine: sites (tenants), accounts, permissions, settings, runtime pages and components, translations, mail, notifications, jobs | anything every extension needs; the reference for patterns |
| `mishka_cms_builder` | the visual editor of pages, layouts and components | the canvas, its panels, drag and drop |
| **Extensions of the CMS** | | |
| `mishka_blog` | posts, bloggers, comments, ratings, feeds | the reference for an extension |
| `mishka_document` | versioned docs in many languages, with reviews | the reference for an extension |
| `mishka_automation` | workflows, AI models and agents, MCP, channels, knowledge | anything with AI: other extensions ask it |
| `mishka_commerce` | the shop: products, stock, carts, orders | selling; still being built |
| `mishka_cms_migration` | brings a WordPress site into the CMS | imports from another system |
| `mishka_cms_auth_google`, `_github`, `_slack`, `_discord` | one sign-in provider each, as a plugin | the smallest real examples of a plugin |
| **Libraries, usable without the CMS** | | |
| `mishka_installer` | plugins, events and hooks | an extension point |
| `mishka_gervaz` | admin tables and forms as a DSL on Ash resources | a table, a form, a field type, an error a person sees |
| `guarded_struct` | structs with validation, sanitizing and nesting | the shape of an input, an option or an answer |
| `mishka_pay` | payments: Stripe, PayPal, more as plugins | any payment; the model for a package's `mix ci`, `AGENTS.md` and test kit |
| `mishka_slug` | slugs that keep the script of the language | an address made from a title |
| `mishka_chelekom` | UI components for Phoenix and LiveView | a component; also how we write Igniter tasks |

Private repos are not listed here, since this page may stand in a public one.

### Who depends on whom

```
guarded_struct
  ├─ mishka_installer ── mishka_pay
  ├─ mishka_slug
  └─ mishka_chelekom
mishka_gervaz

mishka_cms_core          uses installer, guarded_struct, gervaz, slug; so do most extensions
  ├─ mishka_cms_builder
  ├─ mishka_cms_auth_*
  └─ the extensions      blog, document, automation, migration; commerce also uses pay
        └─ mishka_cms    the host; ships with the builder, blog, document and the sign-ins
```

A dependency points up in this tree, never down: the core knows no extension, and a library knows no CMS. What two extensions
share goes into the core or a library. One extension reaches another as an optional dependency only: through its events, or with
modules that are compiled only when the other one is there. Such optional ones today: automation knows the builder, migration the blog.

## This project

```
mishka_cms/
├── AGENTS.md                    the rules, read first; CLAUDE.md, GEMINI.md, .cursorrules only point to it
├── README.md                    what a person gets, how to install
├── GLOSSARY.md                  one word for one idea
├── FRICTION.md  TODO.md         what an agent had to guess; the known gaps
├── CHANGELOG.md  SECURITY.md
├── mix.exs                      every extension of the host through mishka_dep/2; the `ci` alias
├── Dockerfile  rel/             the image and the release
│
├── lib/
│   ├── mishka_cms/              the application, its repo, release tasks
│   │   ├── application.ex       the boot order: repo, Oban, the core's caches, endpoint, engine, boot
│   │   ├── plugs/               the gates in front of a site: not installed, offline, uploads
│   │   └── dev/                 the asset watcher and the copier of JS files
│   ├── mishka_cms_web/
│   │   ├── endpoint.ex, router.ex   the pipelines, and where the routes of the extensions are mounted
│   │   ├── live/                runtime_live (every page of a site), draft_preview_live, install_live
│   │   ├── controllers/         error_html, error_json, the CSS of a preview
│   │   ├── components/          core components and the root layouts
│   │   ├── ash_json_api_router.ex, graphql_schema.ex, graphql_socket.ex   the two APIs, from the domains the config lists
│   │   └── gettext.ex, request_log.ex, telemetry.ex
│   └── mix/tasks/               cms.state, compile_static_css, copy_js_assets
├── assets/                      a bun project: js/ (admin, site, text editor, code editor, preview) with its tests, css/
├── config/                      which extensions and domains are loaded, queues, headers; runtime.exs reads the environment
├── priv/
│   ├── gettext/                 the site's own catalogue
│   └── repo/                    seeds; the migrations are generated here and never committed
├── examples/                    a CORS test page, a Docker setup
├── __extensions/                local checkouts of our packages; never committed
├── test/
│   ├── mishka_cms/  mishka_cms_web/  mix/   the same paths as lib/, and rules across packages
│   ├── support/                 ConnCase, DataCase, Factory, Packages, SeedProbe
│   └── fixtures/                kits a test reads
│
├── docs/
│   ├── INDEX.md                 every page, start here
│   ├── STRUCTURE.md             this page
│   ├── principles/              how we write Elixir in any project
│   ├── agents/                  how it is done here, one topic a page
│   ├── adr/                     decisions, with their reasons
│   ├── artifacts/  handoffs/    illustrated guides; work passed on
│   └── REVIEW.md  contracts.md  guardrails.md
├── .claude/
│   ├── skills/                  the steps of a job
│   ├── hooks/                   stops commands that lose work
│   └── settings.json            what an agent may do
├── .github/                     CI.md and the workflows every Mishka repo calls
├── .githooks/                   the check before a commit, the notes before a push
└── LICENSES/  REUSE.toml        the licence of each file
```

## Where does it go?

| You have | It goes to |
|---|---|
| a rule about data, a resource, an admin page | the core or an extension, never here |
| something every page of a site does | `live/runtime_live.ex` when it is about the visit; the core when it is about the page |
| something in front of every request | a plug, in `plugs/` here or in the core, and its place in `router.ex` |
| a word a visitor or an admin reads | gettext, where it is drawn (`agents/words.md`) |
| code in the browser | `assets/js/`; a hook only one extension uses is in that extension |
| a point where others may join in | an event, with its row in `agents/events-and-plugins.md` |
| a rule that holds across packages | a test in `test/mishka_cms/` |
| a rule for agents | the page of its topic; one line in `AGENTS.md` only when every task needs it |
| a reason somebody will ask for | a decision in `adr/` |

How a folder with `__` names its module, the rules for helpers, and the trees of the core, the builder and the host: the
`mishka-code-design` skill, `references/structure.md`.
