# Working here: clones, servers, browser checks, gaps

## Tests on their own

`MIX_ENV=test .github/scripts/generate_migrations.sh setup` once (the schema is generated and gitignored), then `mix test`. The
files tagged `:slow` are left out; `mix test --include slow` runs them, as CI does on `master`. PostgreSQL on `localhost`, database `mishka_cms_test<MIX_TEST_PARTITION>`. Give each worktree its
own `MIX_TEST_PARTITION`, since two suites on one database break each other. An old generated schema that no longer matches: use a fresh worktree, never edit a migration.

Never export `MIX_ENV` for `mix test` (`config/test.exs` says why).

## Sibling packages

`mix.exs` takes a Mishka package from `__extensions/<name>` when that folder is there, else the Hex release; `MISHKA_DEPS=hex` always takes
Hex, as CI does. A fresh worktree has no `__extensions/`. Know which one you compiled against.

## Which repo a fix goes to

Put each fix in the repo that owns the behaviour (the table of `AGENTS.md`). Nothing is pushed to `master` directly:
`.claude/hooks/block-dangerous-git.sh` refuses `git push` from an agent's shell: leave the branch
committed and say so, and the owner (or a session the owner allows) pushes it and opens the PR.
When a fix needs another package's new release, that package is released first.

## Skills

`.claude/skills/` holds Mishka's skills (code design, CI, release, localize, verify), the Elixir skill and Matt
Pocock's engineering skills (MIT).

What the tree does not say:

- The shared CI of every Mishka repo is here: `.github/workflows/mishka-*.yml`, explained in `.github/CI.md`. A change there reaches all of
  them by its tag (the skill `mishka-ci`).
- `mishka_data/`, made as the CMS runs, holds the plugin registry, uploads and compiled pages. It is never committed.
- JavaScript is a bun project, never npm: `mix assets.setup`, and `bun run test` in `assets/`.
- After an extension changed its hooks, the served `app.js` may be the old one: `bun install --frozen-lockfile` in `assets/`, then
  `mix esbuild mishka_cms`.

## The host

- Local development runs in this repo, with the packages you change linked in `__extensions/`. Local config and
  local `mix.exs` lines are never committed.
- Every link given to the owner, whether in a message, a handoff, an issue or an artifact, uses
  `http://localhost:<port>` (for example `http://localhost:<port>/auth?master_user=true`), never `127.0.0.1`. An agent
  may still use `127.0.0.1` inside its own browser to keep sign-ins apart.

- **A pushed piece on the host.** The host compiles the checkout its `__extensions/` holds, so a pushed
  piece shows only after that checkout is pulled (`git pull --ff-only`) and the server restarted. A 500
  with `PendingCodegen` after the restart means a resource changed (yours or another lane's): run
  `mix ash.codegen <what_changed>` and `mix ash.migrate` here (the migrations are
  gitignored), then reload.
- **A new or changed route**: the core's `extension_routes/1` calls each extension's `Routes`
  module in the router's body (mishka_cms_core#228, `65bb81ca`), a compile-time dependency, so a
  plain `mix compile` in the host follows a new route. With an older core, run `mix compile --force`.

## Working in parallel

The owner's checkouts, port 4040 and the `mishka_cms_dev` database are the owner's test bench:
agents read them only. Each agent works in its own clone or worktree (`<repo>_eN`), with its own
port, its own database (`DB_NAME`), its own `MIX_TEST_PARTITION`, and its own browser tab, opened
at `http://127.0.0.1:<port>`. Links given to the owner say `http://localhost:<port>`.

A task is done when everything it made is committed and pushed on its PR branch. A worktree is removed only after its commits are proven to be there
(`git branch --contains <commit>`, `git status` clean, no stash), so no code is lost.

**One branch per repo.** Before a stage ends, check every repo the work touched: every worktree,
temporary branch and agent clone. Each commit is on the repo's one PR branch;
local config lines of a clone are the only thing left out.

## A browser check

**"e2e" means the owner's Chrome, not Playwright**: when the owner says e2e (or "check it in the
browser"), open the page in the owner's own Chrome through the Claude in Chrome extension
(`mcp__claude-in-chrome__*` tools), sign in as the dev seed admin, and use the page as a person
would: every option on the page, bad input, reload, two tabs, phone width, empty state. Compare it
with its board in the design, when there is one. Never write Playwright or Wallaby tests for this, and never
switch to another browser on your own. Chrome cannot reach a server started inside the agent's
sandbox, so the owner starts the server, or it runs outside the sandbox. Report what was checked,
what broke, and the page's console and server log errors.

**Test accounts on localhost need no ask**: on a local dev server the agent may use the existing
test accounts or create any master or site-admin test account itself, with a generated password.
Keep every password in the local credentials file outside the repo, never in chat, a commit or an
issue. Check both roles. A site admin signs in in a separate browser profile (the built-in browser
pane), so the master session in Chrome is never signed out.

The steps, from a fresh clone, are the skill `verify` (`.claude/skills/verify/SKILL.md`). A check signs in once per role, and
every control has a `data-testid`.

**Dev data for a hand check**: a new permission name of the core or an extension is on the local site only after
`MishkaCmsCore.Install.Bootstrap.ensure_permissions/1` runs against the dev database. To end something that waits without waiting, set its time in UTC
(`(now() at time zone 'utc') - interval '1 minute'`; moments are stored in UTC and psql's `now()`
is local) and its trigger ends it within a minute, or run its system action as its test does.

**The check on GitHub.** `CI` runs against the Hex releases of the Mishka packages: it proves what a person installs. What needs an
unreleased one waits for its release.

## What is there already

Hard rule 3 in full. **Reuse before you write, mishka_cms_core first**: it is in every Mishka project and already has most helpers an
extension needs (permissions, tenant and site checks, the admin site pick, settings, activity, notices, install, test
factories, gettext, the admin UI adapter and components). Search it (`__extensions/mishka_cms_core` or `deps/mishka_cms_core`) before
writing any helper; when it lacks a generic one, add it there, not here. Then Ash, AshOban, mishka_installer events, mishka_gervaz, guarded_struct, and
`Phoenix.LiveView.JS` before a JS hook.

## Learn from the existing code

Before writing a new piece, find the same shape already built and follow it (paths are in the
`__extensions/` folder of the CMS checkout, or in `deps/`):

| For | Read |
|---|---|
| tenant rules, runtime state, boot, orchestration, provisioning | `mishka_cms_core/lib/mishka_cms_core/runtime/` (`handlers/`, `extension_provision.ex`, `extension_kit.ex`, `_tenant_required_errors.ex`) |
| an extension's whole wiring: application, routes, sidebar, provision, kit, repo | `mishka_blog/lib/` and `mishka_document/lib/` |
| plugins on installer events | `mishka_blog/lib/mishka_blog/plugins/` and `mishka_document/lib/mishka_document/plugins/` (`installer.ex`, `agent_operations.ex`, `page_*`, `sitemap_urls.ex`) |
| every mishka_gervaz table, form, filter, search box, site picker and row action | `mishka_cms_core/lib/mishka_cms_core/runtime/resources/` (`page.ex`, `layout.ex`, `redirect.ex`), `mishka_blog/lib/mishka_blog/resources/` (`tag.ex`, `comment.ex`, `team.ex`) and `mishka_document/lib/mishka_document/resources/` (`section.ex`, `workspace_version.ex`) |
| custom mishka_gervaz templates | `mishka_blog/lib/mishka_blog_web/templates/` (`post_card.ex`, `collection_card.ex`) and `mishka_document/lib/mishka_document_web/templates/`, with `MishkaCmsCoreWeb.Templates.CardChrome` |
| a provider behind a contract, stand-ins for it, a test kit shipped in `lib/` | `mishka_pay/lib/mishka_pay/` (`test.ex`, `provider_case.ex`, `__test/`) |
| areas folded into one application, plugin kinds, a store of settings, emails, imports, webhooks | `mishka_commerce/lib/mishka_commerce/` |
| runs, jobs that are retried, decisions of a person, live record pages | `mishka_automation/lib/mishka_automation/` |

## Known gaps

A gap is a limit, a missing piece or a TODO written anywhere: an artifact, a doc, a handoff, a code
comment, a PR body. A gap lives in the plan: written once, it is tracked in `TODO.md` and an issue.

- The commit that writes a gap adds its `TODO.md` line, with the GitHub issue's link. Search the
  issues first; a new one follows the library-bug shape in `docs/contracts.md` (a fenced example,
  the workaround, `Done when`).
- An artifact's "Gap." callout links its issue.
- The PR that fixes a gap removes its `TODO.md` line and updates every place that names it: the
  guide, the docs, the code comment.
- Before a task ends, `grep -rni "gap" docs` and `grep -rn "# TODO" lib`, and check each hit
  against `TODO.md`. No test holds this here yet (`mishka_automation/test/mishka_automation/todo_lines_test.exs` is one to copy).
