# Generators, macros and DSLs

Hard rules 8 and 9 in detail: which Igniter task makes what, and what a macro or a DSL needs. Read it before you
add a dependency, a mix task, a macro or a DSL. A resource is made in the core or in an extension.

- `mix.exs` and `mix.lock` are committed together; the generated migrations stay uncommitted.
- Before Igniter code, read how Mishka Chelekom does it
  (<https://github.com/mishka-group/mishka_chelekom>, its mix tasks).
- A dependency line in `mix.exs` of a Mishka package uses `mishka_dep/2`, so a sibling checkout is picked up.

## The rules

Hard rules 8 and 9 in full.

- **Generate with Igniter, never by hand or with plain mix**: every project, dependency, resource,
  domain, migration and install step comes from an Igniter task, never `mix new`, `mix phx.new` alone or a hand
  edit of `mix.exs`. **Every new mix command we ship is an `Igniter.Mix.Task`** (owner, 2026-12-21), never a bare
  `Mix.Task`; `cms.state`, `compile_static_css` and `copy_js_assets` are older. Only a check that writes no file, such as a Credo or CI task, may be one, and it says why. Edit
  what the task wrote; never write a migration or a snapshot yourself. The task for each, and what to read
  before writing Igniter code: `docs/agents/generators.md`. The task also does the wiring a hand edit forgets.
- **Spark DSLs are kept current before every commit.** A change to a DSL of ours is committed with its formatter
  entry, cheat sheet and doc links (the commands are in `docs/agents/generators.md`), and `mix ci` checks them. This repo has none; the
  commit that adds the first DSL adds those steps to `mix ci`.
- **Every macro is a Spark DSL, an Ash extension when it can be** (owner, 2026-12-21: in every place that
  needs one): a DSL, a `use` that writes code
  or any `defmacro` that declares something is built with Spark (`Spark.Dsl`,
  `Spark.Dsl.Extension`: sections, entities, transformers, verifiers, an `Info` module), never
  hand-written macros. When it configures a resource or a domain, make it an Ash extension
  (`extensions: [...]`), as `GuardedStruct.AshResource` and `MishkaGervaz.Resource` are. Plain
  `defmacro` stays only where Spark has no place (an `ExUnit.CaseTemplate`, a one-line guard).

## Which task

- a project: `mix igniter.new <name>` (Phoenix: `mix igniter.new <name> --with phx.new`);
- a dependency: `mix igniter.install <package>` (it runs the package's own installer), then
  `MIX_ENV=dev mix usage_rules.sync --yes`, which adds its usage rules to the end of `AGENTS.md`;
- the migrations and snapshots of the loaded extensions: `mix ash.codegen <name>` ([ash.md](ash.md));
- a new mix task of our own: `mix igniter.gen.task`.

Run with `--dry-run` first when the change
is large.

## Before writing Igniter code

**Before writing any Igniter code** (our own task, an installer, a generator), read how
Mishka Chelekom does it: its mix tasks are the best source to learn Igniter from
(`mishka_chelekom/lib/mix/tasks/`: `mishka_chelekom.install.ex`, `mishka.ui.gen.component.ex`,
`mishka.ui.add.ex`, `mishka.assets.install.ex`, and the rest; repo
https://github.com/mishka-group/mishka_chelekom), with its docs (`README.md`, `usage-rules.md`,
https://hexdocs.pm/mishka_chelekom) and the Igniter docs (https://igniter.hexdocs.pm/readme.html).

## A macro

Every macro that declares something is a Spark DSL, an Ash extension when it can be (rule 9).

## When this repo defines a DSL of its own

Run `mix spark.formatter
--extensions <list>` (the `locals_without_parens` in `.formatter.exs`), `mix spark.cheat_sheets
--extensions <list>` and `mix spark.replace_doc_links`, then `mix format`, and commit what they
change; CI then runs them with `--check`. Pin the extension list once in `mix.exs` as aliases, as
`guarded_struct/mix.exs` does.

## Usage rules of a library

Before using a library, read its rules: the end of `AGENTS.md` links those of every dependency
that ships them. After a dependency is added, removed or renamed, run `mix usage_rules.sync --yes` and
commit what it writes between its markers; never edit those lines by hand.
