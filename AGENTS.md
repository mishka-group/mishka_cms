# Mishka CMS host: agent rules

The Phoenix app that runs Mishka CMS. It installs `mishka_cms_core`, `mishka_cms_builder`,
`mishka_blog`, `mishka_document` and the sign-in extensions from Hex. For local work they are linked
in `__extensions/` (`mishka_dep` in `mix.exs` takes the folder when it is there).

## Read first

- `.claude/skills/mishka-code-design/`: how Mishka code is written. Follow it for every change.
- `.claude/skills/mishka-release/` (the release waves) and `.claude/skills/mishka-ci/`.
- `docs/INDEX.md`: the handbook (contracts, guardrails), `GLOSSARY.md`, `docs/adr/`, and the newest
  file in `docs/handoffs/`.
- UI kit components come from Mishka Chelekom: read its usage rules
  (https://github.com/mishka-group/mishka_chelekom/blob/master/usage-rules.md) before touching a kit.

**When the skill and this file disagree, follow the skill** and write the two lines in `FRICTION.md`, so one of them is put
right. A decision here that names the owner and a date stands over the skill.

| Before you | Read |
|---|---|
| write Elixir: a function, a process, an error, a test, a dependency | the one page of `docs/principles/README.md` that fits |
| add a file, a folder or a dependency, or look for which repo has something | `docs/STRUCTURE.md` |
| start a clone, a server or a browser check; look for code to copy; write a TODO or a limit; end a task | `docs/agents/working.md` |
| write a word a person reads | `docs/agents/words.md` |
| format a number or a date; touch languages or translations | `.claude/skills/mishka-localize-image/SKILL.md` |
| add a dependency, a mix task, a macro or a DSL | `docs/agents/generators.md` |
| touch the repo, the migrations, the queues or the config of Ash | `docs/agents/ash.md` |
| touch the router, the endpoint, the boot order, or how an extension is loaded | `docs/agents/extension-wiring.md` |
| change what a visitor is served: a page, an error page, a preview, a file | `docs/agents/visitor-pages.md` |
| fire, add or change an event | `docs/agents/events-and-plugins.md` |
| write a test | `docs/agents/testing.md` |
| change something other code or another repo leans on | `.claude/skills/blast-radius/SKILL.md` |
| see a change working as a person would | `.claude/skills/verify/SKILL.md` |
| commit, open an issue or a PR, hand over | `docs/contracts.md` |
| review a change | `docs/REVIEW.md` |
| read, make or label an issue | `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md` |
| look for a word or a decision | `GLOSSARY.md`, `docs/adr/README.md` (`docs/agents/domain.md` says how) |
| watch a running node; meet a page that hangs, a job that stalls or a message that never comes; memory or CPU that grows | `docs/agents/insider.md` to record it, `docs/agents/recon.md` to ask one question or see the calls of a function; `docs/agents/debugging-tools.md` for a page that breaks on a click, and to look for deadlocks and races |

## Where a change goes

Every change is a commit on a branch with a pull request to `master`; **the owner merges**. The git hook refuses `git push` from an
agent's shell: leave the branch committed and say so. Never try another spelling.

Put each fix in the repo that owns the behaviour; when it needs another package's new release, that one is released first:

| The fix is in | Repo |
|---|---|
| the endpoint, the router, the boot order, the runtime's LiveView, the install wizard, the error page, the gates in front of a site, the browser code of the admin and the sites, the shared CI | this repo |
| tenants, accounts, settings, mail, media, compiling and serving a site's rows, the admin's pages | `mishka_cms_core` |
| the visual editor | `mishka_cms_builder` |
| posts, documentation, a sign-in provider, any other feature | its extension, never here |
| events, hooks, plugin registration and order | `mishka_installer` |
| a gervaz table or form that cannot do the job | `mishka_gervaz` |

## Layout

| Path | Holds |
|---|---|
| `lib/mishka_cms_web/` | endpoint, router, `controllers/error_html.ex`, layouts |
| `config/` | the extensions the host loads, Oban queues, the security headers |
| `assets/` | a bun project: TipTap, CodeMirror, vitest |
| `test/mishka_cms/` | project checks: rules across packages, and the agent files' own test |
| `lib/mix/tasks/cms.state.ex` | `mix cms.state`: a record as plain text |
| `.githooks/` | the commit hook |
| `.claude/skills/` | Mishka skills (code design, CI, release) and Matt Pocock's engineering skills (MIT) |

## Run it

- The gate: `MISHKA_DEPS=hex mix ci`. Every step but `test` passes before a push; CI's lint stops at
  its first failure.
- Once per clone: `mix hooks` (format and credo on staged files before each commit).
- A fresh clone or worktree has no migrations: `MIX_ENV=test .github/scripts/generate_migrations.sh setup`, then `mix test`.
- The owner's checkouts, port 4040 and the `mishka_cms_dev` database are only read. Work in your own clone or worktree, with its own
  `MIX_TEST_PARTITION`, `DB_NAME` and `PORT` (`docs/agents/working.md`).
- The state of a record, as text: `mix cms.state <resource> <id> [--site <site_id>]`.
- Local extensions: link them in `__extensions/`. Local config, `mishka_data/` and local `mix.exs`
  lines are never committed.

## Dependencies' usage rules

Before using a library, read its usage rules: the links at the end of this file, written by
`mix usage_rules.sync` from every dependency that ships them (Ash and its extensions, Phoenix,
mishka_gervaz, guarded_struct, Elixir, OTP). Search their docs with `mix usage_rules.search_docs
<query> -p <package>`. After adding or updating a dependency, run `mix usage_rules.sync --yes` and
commit the new links. `usage_rules` is a dev-only dependency at its newest release; a Mishka project
without it should add `{:usage_rules, "~> <newest>", only: [:dev]}` and a `usage_rules:` entry in
`project/0` (see this repo's `mix.exs`), then sync.

## Tenants

- **Site**: one tenant, served on its own host. Tenant resources carry `site_id`.
- **Master user**: a user with no `site_id` (`MishkaCmsCore.Accounts.Helper.master_user?/1`). It
  reaches every site; what it may do there is set by its permissions. A master who is a full dashboard
  admin can do everything, the Oban dashboard included. Masters sign in at `/auth?master_user=true`.
- **Site user**: a user with a `site_id`. It reads and writes only its own site, whatever it holds;
  passing another site's tenant or naming another site reads nothing.
- **Global record**: a row with no `site_id` on a resource that allows it (component, layout, page,
  stylesheet, JS hook, error page, media, setting). Every site sees it next to its own rows
  (`Preparations.SiteWithGlobals`); only a master writes it.

## Hard rules

1. **Think before coding**: state your assumptions; when a request can be read more than one way,
   ask instead of guessing; push back with reasons.
2. **Simplicity first**: no unrequested features, abstractions or configurability; if 200 lines could
   be 50, rewrite. Never cut validation, security or error handling to get there.
3. **Reuse before you write**: Ash, mishka_installer events, mishka_gervaz, guarded_struct, and
   `Phoenix.LiveView.JS` before a JS hook.
4. **Performance and safety first**: no `rescue`, `try` or `catch` on a path many users hit unless
   nothing else works; count the queries a change adds.
5. **Local-only stays local**: an extension linked for development, and its config lines, are never
   committed to `mix.exs`, `mix.lock` or `config/`.
6. **Newest versions**: every dependency at its newest release; JS through bun; every TipTap package
   on one version.
7. **No private repository names** in this public repo.
8. **Generate with Igniter**: a project, dependency, resource, domain or install step comes from an
   Igniter task (`mix igniter.new`, `mix igniter.install <package>`, `mix ash.gen.resource`,
   `mix igniter.gen.task`), then `mix ash.codegen <name>` for migrations; never plain `mix new` or a
   hand edit of `mix.exs`. Before writing any Igniter code (a task, an installer, a generator), read
   how Mishka Chelekom does it: its mix tasks are the best source to learn Igniter from
   (https://github.com/mishka-group/mishka_chelekom/tree/master/lib/mix/tasks), with its docs
   (https://hexdocs.pm/mishka_chelekom) and Igniter's (https://igniter.hexdocs.pm/readme.html).
9. **Every macro is a Spark DSL, an Ash extension when it can be**: a DSL, a `use` that writes code or
   any `defmacro` that declares something is built with Spark (`Spark.Dsl`, `Spark.Dsl.Extension`:
   sections, entities, transformers, verifiers, an `Info` module), never hand-written macros. When it
   configures a resource or a domain, make it an Ash extension (`extensions: [...]`), as
   `GuardedStruct.AshResource` and `MishkaGervaz.Resource` are. Plain `defmacro` stays only where
   Spark has no place (an `ExUnit.CaseTemplate`, a one-line guard). Before a commit that touches a
   DSL, run `mix spark.formatter`, `mix spark.cheat_sheets` and `mix spark.replace_doc_links`, then
   `mix format`.

The rules below hold in every Mishka CMS project. Their numbers are this file's own: another repo numbers them otherwise, so name a
rule by its words when you write to one. A rule is a duty for new code.

**Migrations and resource snapshots are made and changed only by `mix ash.codegen <name>`, never by hand**, because the next codegen
writes a wrong one from what drifted (`docs/agents/ash.md`).

10. **Ash for everything**: data, rules and work live in Ash resources and actions. No Ecto query, no context module and no
    business logic in a LiveView when Ash can say it. A resource belongs to the core or an extension; this repo has none.
11. **Plugin-based everywhere**: what another package may want to extend fires a Mishka Installer event
    (`docs/agents/events-and-plugins.md`). The code of the host names no extension: `mix.exs`, `config/` and the tests do.
12. **mishka_gervaz for every table and every form**: an admin page is the core's or an extension's, and gervaz draws it. The install
    wizard is the one form drawn by hand here, since it runs before there is a site.
13. **No secrets** in files, issues, commits or chat, and nothing of a person in a log, telemetry or job when code fails
    (`docs/principles/errors.md`). The host's keys come from the environment (`config/runtime.exs`); a site's keys are core `:secret`
    settings.
14. **guarded_struct for every shape**: a new struct or a map with known keys is one nested shape made through `builder/1`, never
    `defstruct`.
15. **Read the newest docs first**, of the version in `mix.lock`. Never write an API from memory (`docs/principles/libraries.md`).
<!-- REUSE-IgnoreStart -->
16. **Apache-2.0 and REUSE**: every new source file starts with the SPDX header `mix.exs` has, and `reuse lint` passes before a
    push (`docs/contracts.md`).
<!-- REUSE-IgnoreEnd -->
17. **Every word a person reads goes through gettext, the CMS's way**, never a literal, `inspect/1` or an exception's text
    (`docs/agents/words.md`).
18. **The code style is the `mishka-code-design` skill, always**, with `docs/principles/`, even for a small fix.
19. **Telemetry wherever it helps, the mishka_installer way**: a step worth watching emits `[:mishka_cms, :<area>, …]`, with a test
    that attaches to it (`docs/principles/telemetry.md`).
20. **The Ash ecosystem first, checked deeply in the newest docs**: what Ash or its extensions offer is used before anything is written.
21. **Read the library's source before writing a helper for it**, and name in the commit what you checked
    (`docs/principles/libraries.md`).
22. **One copy of each helper, in the closest folder of its callers** (`docs/principles/simplicity.md`). One that every project needs is
    added to `mishka_cms_core`.
23. **Every site is isolated by `site_id`**: whoever acts, a plugin, a job or an API call included, has the site and the permissions of
    the acting user, never more. The site of a request is the one of its host, never one a browser sent.
    **What a visitor is not shown, no answer tells**: a filter, a sort or a count gives it away too.
24. **Event names follow one rule**: a new event is `<area>:<thing>:<what>`; a `before_` point that may refuse says no when its plugins
    fail. The older names, such as `RuntimeLive.OnMount.BeforeMount`, stay as they are: plugins listen to them.
25. **Use what the CMS has** and do not build a second one: Activity, `MishkaCmsCore.Notify`, `MishkaCmsCore.Mail`, its people and
    permissions. A public page is kit components on a CMS page, never a LiveView of its own (`docs/agents/visitor-pages.md`).
26. **The same answer for everybody**: nothing a visitor can reach says whether something hidden exists. A page they may not
    open and an address that does not exist answer the same.

## Planning

The plan is issues in the repository the work changes: a plan issue with sub-issues, research as
comments. Read the open issues before starting, and name them in commits and PRs (`Fixes #N`,
`Part of #N`). Release planning lives in `.claude/skills/mishka-release/`.

## The loop

1. Before acting, read the state as text: the server log, page text, the browser console. Not
   screenshots first.
2. After acting, prove it independently: a test written from the requirement, or a review by someone
   who is not the author (`/code-review`).
3. Every guess or missing tool is a row in `FRICTION.md`.
4. A stage ends with no `open` row in `FRICTION.md`: each one closed as a check, a rule, a helper or
   a decision.
5. Do what was asked. Other useful work you see is listed at the end of your report and left alone.
6. When a result surprises you, re-check your own steps first; suspect the tool or the browser last. Say how far you proved it: a unit
   test, a browser, another repo, or the released package. Name what you could not reach and why, never pass over it in silence.
7. Check what another agent reports, in the code or by running it, before you act on it.

## Testing

No sleeps, retries or longer timeouts: wait on messages and telemetry. Run only the tests a change
touches while working; the full suite runs on CI. Browser tests act like a real user (bad input,
reload, two tabs, phone size), sign in once per role, read the server log and the console, and every
control has a `data-testid`.

- **"e2e" means the owner's Chrome, not Playwright**: `docs/agents/working.md`, "A browser check".
- A test that passed runs again only when something under it changed. For a migration, a permission or site isolation, check as much
  as it needs.
- **The truth test**: a stage that talks to an outside service is done only after its flow ran once against that service's test side.

## Commits and pull requests

The exact shapes are in `docs/contracts.md`.


- One open PR per repo; a new task is a commit in it. Commits are
  `type(scope): what the code now does`, staged by path.
- A PR body is short and organized, for the tester:
  - `## 👀 At a glance`: a Mermaid diagram (before and after, or the flow) with emojis, readable at
    first glance. GitHub draws it as a picture.
  - One row per problem: **Before**, **Now**, **Test it** (the fastest way to check, with the
    expected result).
  - Where it helps, the code that changed, shown small (a diff sketch or a tree) with one line on
    what it does.
  - One checks line, and `Fixes #N` (or `Part of #N`) for the issue it closes.
  - No cause essays, file lists or anything the tester does not need.
- Never amend, force-push or rebase what is pushed: others build on it.
- Only the owner merges, releases or deploys.
- **A shared file for agents that changes or is added here goes to [my-ai-project-setup](https://github.com/shahryarjb/my-ai-project-setup) too, as a PR**: a skill, a
  hook, a check, a principle, a guide or a rule that holds in every project. The steps: `docs/contracts.md`, "A shared file changed".
- The commit that leaves a gap adds its `TODO.md` line; the one that fixes it removes the line.

## Task end

Commits, the check results, the guesses (rows in `FRICTION.md`), what is left, and a handoff
`docs/handoffs/YYYY-MM-DD-<task-slug>.md` written with the `writing-for-agents` skill. There is no
root handoff file: the newest file in `docs/handoffs/` is the handoff. Before it, the list of `docs/contracts.md`, "Landing", is done.

<!-- usage-rules-start -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:elixir-start -->
## usage_rules:elixir usage
[usage_rules:elixir usage rules](deps/usage_rules/usage-rules/elixir.md)
<!-- usage_rules:elixir-end -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:otp-start -->
## usage_rules:otp usage
[usage_rules:otp usage rules](deps/usage_rules/usage-rules/otp.md)
<!-- usage_rules:otp-end -->
<!-- ash-start -->
## ash usage
_A declarative, extensible framework for building Elixir applications._

[ash usage rules](deps/ash/usage-rules.md)
<!-- ash-end -->
<!-- ash:actions-start -->
## ash:actions usage
[ash:actions usage rules](deps/ash/usage-rules/actions.md)
<!-- ash:actions-end -->
<!-- ash:aggregates-start -->
## ash:aggregates usage
[ash:aggregates usage rules](deps/ash/usage-rules/aggregates.md)
<!-- ash:aggregates-end -->
<!-- ash:authorization-start -->
## ash:authorization usage
[ash:authorization usage rules](deps/ash/usage-rules/authorization.md)
<!-- ash:authorization-end -->
<!-- ash:calculations-start -->
## ash:calculations usage
[ash:calculations usage rules](deps/ash/usage-rules/calculations.md)
<!-- ash:calculations-end -->
<!-- ash:code_interfaces-start -->
## ash:code_interfaces usage
[ash:code_interfaces usage rules](deps/ash/usage-rules/code_interfaces.md)
<!-- ash:code_interfaces-end -->
<!-- ash:code_structure-start -->
## ash:code_structure usage
[ash:code_structure usage rules](deps/ash/usage-rules/code_structure.md)
<!-- ash:code_structure-end -->
<!-- ash:data_layers-start -->
## ash:data_layers usage
[ash:data_layers usage rules](deps/ash/usage-rules/data_layers.md)
<!-- ash:data_layers-end -->
<!-- ash:exist_expressions-start -->
## ash:exist_expressions usage
[ash:exist_expressions usage rules](deps/ash/usage-rules/exist_expressions.md)
<!-- ash:exist_expressions-end -->
<!-- ash:generating_code-start -->
## ash:generating_code usage
[ash:generating_code usage rules](deps/ash/usage-rules/generating_code.md)
<!-- ash:generating_code-end -->
<!-- ash:migrations-start -->
## ash:migrations usage
[ash:migrations usage rules](deps/ash/usage-rules/migrations.md)
<!-- ash:migrations-end -->
<!-- ash:query_filter-start -->
## ash:query_filter usage
[ash:query_filter usage rules](deps/ash/usage-rules/query_filter.md)
<!-- ash:query_filter-end -->
<!-- ash:querying_data-start -->
## ash:querying_data usage
[ash:querying_data usage rules](deps/ash/usage-rules/querying_data.md)
<!-- ash:querying_data-end -->
<!-- ash:relationships-start -->
## ash:relationships usage
[ash:relationships usage rules](deps/ash/usage-rules/relationships.md)
<!-- ash:relationships-end -->
<!-- ash:signals-start -->
## ash:signals usage
[ash:signals usage rules](deps/ash/usage-rules/signals.md)
<!-- ash:signals-end -->
<!-- ash:temporal-start -->
## ash:temporal usage
[ash:temporal usage rules](deps/ash/usage-rules/temporal.md)
<!-- ash:temporal-end -->
<!-- ash:testing-start -->
## ash:testing usage
[ash:testing usage rules](deps/ash/usage-rules/testing.md)
<!-- ash:testing-end -->
<!-- ash_authentication-start -->
## ash_authentication usage
_Authentication extension for the Ash Framework._

[ash_authentication usage rules](deps/ash_authentication/usage-rules.md)
<!-- ash_authentication-end -->
<!-- ash_events-start -->
## ash_events usage
_The extension for tracking changes to your resources via a centralized event log, with replay functionality._

[ash_events usage rules](deps/ash_events/usage-rules.md)
<!-- ash_events-end -->
<!-- ash_graphql-start -->
## ash_graphql usage
_The extension for building GraphQL APIs with Ash_

[ash_graphql usage rules](deps/ash_graphql/usage-rules.md)
<!-- ash_graphql-end -->
<!-- ash_graphql:custom_types-start -->
## ash_graphql:custom_types usage
[ash_graphql:custom_types usage rules](deps/ash_graphql/usage-rules/custom_types.md)
<!-- ash_graphql:custom_types-end -->
<!-- ash_graphql:domain_configuration-start -->
## ash_graphql:domain_configuration usage
[ash_graphql:domain_configuration usage rules](deps/ash_graphql/usage-rules/domain_configuration.md)
<!-- ash_graphql:domain_configuration-end -->
<!-- ash_graphql:resource_configuration-start -->
## ash_graphql:resource_configuration usage
[ash_graphql:resource_configuration usage rules](deps/ash_graphql/usage-rules/resource_configuration.md)
<!-- ash_graphql:resource_configuration-end -->
<!-- ash_json_api-start -->
## ash_json_api usage
_The JSON:API extension for the Ash Framework._

[ash_json_api usage rules](deps/ash_json_api/usage-rules.md)
<!-- ash_json_api-end -->
<!-- ash_oban-start -->
## ash_oban usage
_The extension for integrating Ash resources with Oban._

[ash_oban usage rules](deps/ash_oban/usage-rules.md)
<!-- ash_oban-end -->
<!-- ash_oban:best_practices-start -->
## ash_oban:best_practices usage
[ash_oban:best_practices usage rules](deps/ash_oban/usage-rules/best_practices.md)
<!-- ash_oban:best_practices-end -->
<!-- ash_oban:debugging_and_error_handling-start -->
## ash_oban:debugging_and_error_handling usage
[ash_oban:debugging_and_error_handling usage rules](deps/ash_oban/usage-rules/debugging_and_error_handling.md)
<!-- ash_oban:debugging_and_error_handling-end -->
<!-- ash_oban:defining_triggers-start -->
## ash_oban:defining_triggers usage
[ash_oban:defining_triggers usage rules](deps/ash_oban/usage-rules/defining_triggers.md)
<!-- ash_oban:defining_triggers-end -->
<!-- ash_oban:multi_tenancy_support-start -->
## ash_oban:multi_tenancy_support usage
[ash_oban:multi_tenancy_support usage rules](deps/ash_oban/usage-rules/multi_tenancy_support.md)
<!-- ash_oban:multi_tenancy_support-end -->
<!-- ash_oban:scheduled_actions-start -->
## ash_oban:scheduled_actions usage
[ash_oban:scheduled_actions usage rules](deps/ash_oban/usage-rules/scheduled_actions.md)
<!-- ash_oban:scheduled_actions-end -->
<!-- ash_oban:setting_up_ash_oban-start -->
## ash_oban:setting_up_ash_oban usage
[ash_oban:setting_up_ash_oban usage rules](deps/ash_oban/usage-rules/setting_up_ash_oban.md)
<!-- ash_oban:setting_up_ash_oban-end -->
<!-- ash_oban:triggering_jobs_programmatically-start -->
## ash_oban:triggering_jobs_programmatically usage
[ash_oban:triggering_jobs_programmatically usage rules](deps/ash_oban/usage-rules/triggering_jobs_programmatically.md)
<!-- ash_oban:triggering_jobs_programmatically-end -->
<!-- ash_oban:working_with_actors-start -->
## ash_oban:working_with_actors usage
[ash_oban:working_with_actors usage rules](deps/ash_oban/usage-rules/working_with_actors.md)
<!-- ash_oban:working_with_actors-end -->
<!-- ash_phoenix-start -->
## ash_phoenix usage
_Utilities for integrating Ash and Phoenix_

[ash_phoenix usage rules](deps/ash_phoenix/usage-rules.md)
<!-- ash_phoenix-end -->
<!-- ash_phoenix:best_practices-start -->
## ash_phoenix:best_practices usage
[ash_phoenix:best_practices usage rules](deps/ash_phoenix/usage-rules/best_practices.md)
<!-- ash_phoenix:best_practices-end -->
<!-- ash_phoenix:debugging_form_submissions-start -->
## ash_phoenix:debugging_form_submissions usage
[ash_phoenix:debugging_form_submissions usage rules](deps/ash_phoenix/usage-rules/debugging_form_submissions.md)
<!-- ash_phoenix:debugging_form_submissions-end -->
<!-- ash_phoenix:error_handling-start -->
## ash_phoenix:error_handling usage
[ash_phoenix:error_handling usage rules](deps/ash_phoenix/usage-rules/error_handling.md)
<!-- ash_phoenix:error_handling-end -->
<!-- ash_phoenix:form_integration-start -->
## ash_phoenix:form_integration usage
[ash_phoenix:form_integration usage rules](deps/ash_phoenix/usage-rules/form_integration.md)
<!-- ash_phoenix:form_integration-end -->
<!-- ash_phoenix:nested_forms-start -->
## ash_phoenix:nested_forms usage
[ash_phoenix:nested_forms usage rules](deps/ash_phoenix/usage-rules/nested_forms.md)
<!-- ash_phoenix:nested_forms-end -->
<!-- ash_phoenix:union_forms-start -->
## ash_phoenix:union_forms usage
[ash_phoenix:union_forms usage rules](deps/ash_phoenix/usage-rules/union_forms.md)
<!-- ash_phoenix:union_forms-end -->
<!-- ash_postgres-start -->
## ash_postgres usage
_The PostgreSQL data layer for Ash Framework_

[ash_postgres usage rules](deps/ash_postgres/usage-rules.md)
<!-- ash_postgres-end -->
<!-- ash_postgres:advanced_features-start -->
## ash_postgres:advanced_features usage
[ash_postgres:advanced_features usage rules](deps/ash_postgres/usage-rules/advanced_features.md)
<!-- ash_postgres:advanced_features-end -->
<!-- ash_postgres:best_practices-start -->
## ash_postgres:best_practices usage
[ash_postgres:best_practices usage rules](deps/ash_postgres/usage-rules/best_practices.md)
<!-- ash_postgres:best_practices-end -->
<!-- ash_postgres:check_constraints-start -->
## ash_postgres:check_constraints usage
[ash_postgres:check_constraints usage rules](deps/ash_postgres/usage-rules/check_constraints.md)
<!-- ash_postgres:check_constraints-end -->
<!-- ash_postgres:configuration-start -->
## ash_postgres:configuration usage
[ash_postgres:configuration usage rules](deps/ash_postgres/usage-rules/configuration.md)
<!-- ash_postgres:configuration-end -->
<!-- ash_postgres:custom_indexes-start -->
## ash_postgres:custom_indexes usage
[ash_postgres:custom_indexes usage rules](deps/ash_postgres/usage-rules/custom_indexes.md)
<!-- ash_postgres:custom_indexes-end -->
<!-- ash_postgres:custom_sql_statements-start -->
## ash_postgres:custom_sql_statements usage
[ash_postgres:custom_sql_statements usage rules](deps/ash_postgres/usage-rules/custom_sql_statements.md)
<!-- ash_postgres:custom_sql_statements-end -->
<!-- ash_postgres:foreign_keys-start -->
## ash_postgres:foreign_keys usage
[ash_postgres:foreign_keys usage rules](deps/ash_postgres/usage-rules/foreign_keys.md)
<!-- ash_postgres:foreign_keys-end -->
<!-- ash_postgres:migrations-start -->
## ash_postgres:migrations usage
[ash_postgres:migrations usage rules](deps/ash_postgres/usage-rules/migrations.md)
<!-- ash_postgres:migrations-end -->
<!-- ash_postgres:multitenancy-start -->
## ash_postgres:multitenancy usage
[ash_postgres:multitenancy usage rules](deps/ash_postgres/usage-rules/multitenancy.md)
<!-- ash_postgres:multitenancy-end -->
<!-- guarded_struct-start -->
## guarded_struct usage
_Build Elixir structs with validation, sanitization, nested sub-structs, conditional fields, pattern-keyed maps, and an Ash extension. Built on Spark._

[guarded_struct usage rules](deps/guarded_struct/usage-rules.md)
<!-- guarded_struct-end -->
<!-- guarded_struct:api-start -->
## guarded_struct:api usage
[guarded_struct:api usage rules](deps/guarded_struct/usage-rules/api.md)
<!-- guarded_struct:api-end -->
<!-- guarded_struct:ash-start -->
## guarded_struct:ash usage
[guarded_struct:ash usage rules](deps/guarded_struct/usage-rules/ash.md)
<!-- guarded_struct:ash-end -->
<!-- guarded_struct:conditional-start -->
## guarded_struct:conditional usage
[guarded_struct:conditional usage rules](deps/guarded_struct/usage-rules/conditional.md)
<!-- guarded_struct:conditional-end -->
<!-- guarded_struct:core-keys-start -->
## guarded_struct:core-keys usage
[guarded_struct:core-keys usage rules](deps/guarded_struct/usage-rules/core-keys.md)
<!-- guarded_struct:core-keys-end -->
<!-- guarded_struct:derive-start -->
## guarded_struct:derive usage
[guarded_struct:derive usage rules](deps/guarded_struct/usage-rules/derive.md)
<!-- guarded_struct:derive-end -->
<!-- guarded_struct:dsl-start -->
## guarded_struct:dsl usage
[guarded_struct:dsl usage rules](deps/guarded_struct/usage-rules/dsl.md)
<!-- guarded_struct:dsl-end -->
<!-- guarded_struct:errors-start -->
## guarded_struct:errors usage
[guarded_struct:errors usage rules](deps/guarded_struct/usage-rules/errors.md)
<!-- guarded_struct:errors-end -->
<!-- guarded_struct:extensions-start -->
## guarded_struct:extensions usage
[guarded_struct:extensions usage rules](deps/guarded_struct/usage-rules/extensions.md)
<!-- guarded_struct:extensions-end -->
<!-- guarded_struct:validators-start -->
## guarded_struct:validators usage
[guarded_struct:validators usage rules](deps/guarded_struct/usage-rules/validators.md)
<!-- guarded_struct:validators-end -->
<!-- igniter-start -->
## igniter usage
_A code generation and project patching framework_

[igniter usage rules](deps/igniter/usage-rules.md)
<!-- igniter-end -->
<!-- mishka_gervaz-start -->
## mishka_gervaz usage
_Mishka Gervaz is a comprehensive, declarative UI library for the Ash ecosystem — define tables, forms, and data-driven interfaces entirely through DSL, with built-in sorting, filtering, real-time updates, and extensible templates._

[mishka_gervaz usage rules](deps/mishka_gervaz/usage-rules.md)
<!-- mishka_gervaz-end -->
<!-- mishka_gervaz:customization-start -->
## mishka_gervaz:customization usage
[mishka_gervaz:customization usage rules](deps/mishka_gervaz/usage-rules/customization.md)
<!-- mishka_gervaz:customization-end -->
<!-- mishka_gervaz:form-start -->
## mishka_gervaz:form usage
[mishka_gervaz:form usage rules](deps/mishka_gervaz/usage-rules/form.md)
<!-- mishka_gervaz:form-end -->
<!-- mishka_gervaz:mounting-start -->
## mishka_gervaz:mounting usage
[mishka_gervaz:mounting usage rules](deps/mishka_gervaz/usage-rules/mounting.md)
<!-- mishka_gervaz:mounting-end -->
<!-- mishka_gervaz:table-start -->
## mishka_gervaz:table usage
[mishka_gervaz:table usage rules](deps/mishka_gervaz/usage-rules/table.md)
<!-- mishka_gervaz:table-end -->
<!-- mishka_gervaz:troubleshooting-start -->
## mishka_gervaz:troubleshooting usage
[mishka_gervaz:troubleshooting usage rules](deps/mishka_gervaz/usage-rules/troubleshooting.md)
<!-- mishka_gervaz:troubleshooting-end -->
<!-- phoenix:ecto-start -->
## phoenix:ecto usage
[phoenix:ecto usage rules](deps/phoenix/usage-rules/ecto.md)
<!-- phoenix:ecto-end -->
<!-- phoenix:elixir-start -->
## phoenix:elixir usage
[phoenix:elixir usage rules](deps/phoenix/usage-rules/elixir.md)
<!-- phoenix:elixir-end -->
<!-- phoenix:html-start -->
## phoenix:html usage
[phoenix:html usage rules](deps/phoenix/usage-rules/html.md)
<!-- phoenix:html-end -->
<!-- phoenix:liveview-start -->
## phoenix:liveview usage
[phoenix:liveview usage rules](deps/phoenix/usage-rules/liveview.md)
<!-- phoenix:liveview-end -->
<!-- phoenix:phoenix-start -->
## phoenix:phoenix usage
[phoenix:phoenix usage rules](deps/phoenix/usage-rules/phoenix.md)
<!-- phoenix:phoenix-end -->
<!-- sobelow-start -->
## sobelow usage
_Security-focused static analysis for Elixir & the Phoenix framework_

[sobelow usage rules](deps/sobelow/usage-rules.md)
<!-- sobelow-end -->
<!-- usage_rules-start -->
## usage_rules usage
_A config-driven dev tool for Elixir projects to manage AGENTS.md files and agent skills from dependencies_

[usage_rules usage rules](deps/usage_rules/usage-rules.md)
<!-- usage_rules-end -->
<!-- usage_rules:elixir-start -->
## usage_rules:elixir usage
[usage_rules:elixir usage rules](deps/usage_rules/usage-rules/elixir.md)
<!-- usage_rules:elixir-end -->
<!-- usage_rules:otp-start -->
## usage_rules:otp usage
[usage_rules:otp usage rules](deps/usage_rules/usage-rules/otp.md)
<!-- usage_rules:otp-end -->
<!-- usage-rules-end -->
