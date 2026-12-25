# Testing

`mix test` (the alias runs `ash.setup` first). The harness of the core comes with the package (`MishkaCmsCore.Test.*`); what is only ours is in
`test/support/`.

| Module | Gives |
|---|---|
| `MishkaCmsWeb.ConnCase` | a `conn`, the verified routes, the sandbox |
| `MishkaCms.DataCase` | the sandbox, the factory, `errors_on/1` |
| `MishkaCms.Test.Factory` | sites, users, pages and layouts, and posts and workspaces, for a test that needs two extensions at once |
| `MishkaCms.Test.Packages` | where a package's files are, from `__extensions/` or `deps/`: a test never names either folder |
| `MishkaCms.Test.EventCannotRun` | `stub!/1`: an event whose plugins cannot run |
| `MishkaCms.Test.SeedProbe` | an `installer:seed` plugin that records which parts the wizard asked for |
| `MishkaCms.Test.VersionHelpers` | versions of AshPaperTrail, read in order |
| `MishkaCmsCore.Test.Installer` | `register!/3` a plugin for one test |

What belongs here is what needs the host: its endpoint, router, wizard and error page, and more than one extension at once. A test of one
package is in that package.

- Jobs are manual: drain them. No sleeps or retries.
- A tenant change is tested with two sites; a permission change with someone who lacks it.
- A plugin test registers a probe with `register!/3`, which takes it away again when the test ends.
- CI runs its partitions each on its own database (`MIX_TEST_PARTITION`).
- `config/test.exs` sends email to the Swoosh test adapter and a captcha's service to `Req.Test`.
- The files that take more than thirty seconds are tagged `:slow` and left out: `mix test --include slow`, or by their line. CI runs them on
  `master` and a tag, not on a pull request. A package waited for is tagged by what it lacks, as `:draft_css` is (`test/test_helper.exs`).
- `render_async/1` waits one second, set once in `test/test_helper.exs`; no test passes its own.
- The JS hooks have their own tests: `bun run test` in `assets/`.

- Every control has a `data-testid`.
- When a page hangs, a job stalls or a test waits on a message that never comes, watch the running node
  before guessing: [insider.md](insider.md), or [recon.md](recon.md) for one question.

## A structure that helps build the feature

A feature comes with the test structure that helps build it (a kit in `lib/`, contract cases per plugin
kind, stand-ins for outside services, and `Igniter.Test` for every mix task), not only tests of its
output.

Tests here are not a check of one output after the fact. Each feature comes with the test structure
that makes it easy to build, change and prove: a test kit, contract cases, stand-ins and fixtures,
as Mishka Pay and Igniter do. This page is why, and the rules. How a test waits, stays async and is proved is in the
`mishka-code-design` skill, `references/testing.md`.

## Learn from

| Pattern | Where | What to copy |
|---|---|---|
| A test kit shipped in `lib/` for the package and for every project that uses it | `mishka_pay/lib/mishka_pay/test.ex` (`MishkaPay.Test`) | `setup!/0` in `test_helper.exs`; `start_plugin!/1`, `await_plugin!/1` (waits on mishka_installer's message, never sleeps); `put_keys/3`, `stub_http/1` per test process through `$callers`, so tests stay `async: true`; `sweep!/1` to clean what a killed run left |
| A contract case every plugin passes, ours and a project's | `mishka_pay/lib/mishka_pay/provider_case.ex` (`use MishkaPay.ProviderCase, provider: …`) | one `use` line runs the whole contract; each stage adds its operations' contract to the case |
| Stand-ins for outside services | `mishka_pay/lib/mishka_pay/__test/` (`MishkaPay.Test.PayPal`), `mishka_pay/test/support/stripe/stripe_mock.ex` | answer as the real service does, with no keys and no network; live tests run only when their key is set (tags excluded in `test_helper.exs`) |
| Test resources and plugins | `mishka_pay/test/support/` (`ash/`, `providers/`, `listeners/`, `gates/`, `credentials/`) | small real Ash resources and plugins made for tests, a `DataCase` with the SQL sandbox |
| Testing a mix task or installer | `mishka_pay/test/mix/tasks/mishka_pay.install_test.exs`, Igniter's `Igniter.Test` (https://igniter.hexdocs.pm/Igniter.Test.html) | `phx_test_project()` / `test_project()`, `assert_creates/2`, `assert_has_patch/3`, `assert_unchanged/1`; run twice, assert nothing changes; all `async: true`, no files written |

## Learn how Igniter built its own test framework, and build ours the same way

Igniter did not test its tasks by their output files. It made a test framework for itself,
`Igniter.Test` (source: `deps/igniter/lib/igniter/test.ex`, docs:
https://igniter.hexdocs.pm/Igniter.Test.html), and every Igniter task is tested with it. Read the
source before writing our kit. What it does, and what ours copies:

| Igniter.Test | What it gives | The shape for ours |
|---|---|---|
| `test_project(files: …)`, `phx_test_project()` | a whole project in memory, nothing on disk, `async: true` | one call that makes a site, its actors, its plugins and a few rows in the sandbox |
| every assertion takes the igniter and returns it | tests read as one pipe | create, publish, sync, assert each, in one pipe |
| `assert_creates`, `assert_has_patch`, `assert_moves`, `assert_rms`, `refute_creates`, `assert_unchanged` | assert on the effect, as a diff, not on the whole output | assert on rows, mail, jobs and events, not on a whole struct |
| `assert_has_notice`, `assert_has_warning`, `assert_has_issue`, `assert_has_task` | what the task told the user and queued | what the site was told, what was refused and why, which job was queued |
| `apply_igniter/1` | carry the result into the next step of the test | go on from the rows, as after a restart |
| `diff/1`, `puts_diff/1` | show what changed when a test fails | the story of a record as text, line by line |
| run twice, `assert_unchanged` | proves the task is idempotent | the same webhook twice makes one change |

Names to start from, as mishka_automation planned them; the shape is the rule: an
in-memory world, pipeable assertions on effects, a text view for failures.

```elixir
test_world(sites: [:one], plugins: [MyPlugin])
|> run!(record)
|> assert_step(:fetch, :ok)
|> assert_notified(:owner)
|> assert_refused("reason")
|> assert_enqueued(:send)
```

`continue!/1` goes on from the rows, as after a restart, and `puts_journal/1` prints the record as text, step by step.

## The structure

```
test/support/                 the harness of the table above
test/fixtures/                kits a test reads, since a Hex package ships no tests
test/mishka_cms/              the application and the plugs, and the rules that hold across packages
test/mishka_cms_web/          the endpoint, the router, the pages, the wizard, the error page
test/mix/tasks/               the mix tasks
assets/js/**/*.test.js        the browser code
```

Rows a test starts from come from the factory, through the resource's own action. The kit another project uses to test a plugin is the
core's, `mishka_cms_core/docs/agents/testing.md`.

## Rules

1. A feature lands with its test kit functions, contract case and stand-ins, not only its tests;
   the kit follows `Igniter.Test`'s shape (in-memory world, pipeable assertions on effects).
2. Wait on messages and telemetry (`assert_receive`), never `Process.sleep`, retries or a longer
   timeout.
3. `async: true` by default. A test is `async: false` only when it changes something every test sees
   (what it changes), and the reason is written at the top of the module.
4. No network: outside calls go through `Req.Test` stubs or a stand-in; live tests are tagged and
   excluded without their key.
5. Every mix task and installer is tested with `Igniter.Test`, including that a second run changes
   nothing.
6. The suite's setup (registry, repo, Oban, sweep) runs once in `test_helper.exs`, not per test.

7. A visit's queries are counted (`test/mishka_cms_web/live/page_queries_test.exs`). How many rows came back is another question: a page that reads every row of a month into memory
   passes a query count, so a read that adds up has a bound on its rows too.
8. A row made with an actor is made as that person makes it, their permissions checked.
9. What a request may reach of another site is tested with two sites and two hosts.
10. Waiting for a page: a press or a filter answers before the table's own load does, so wait with `render_async/1`, or until
    the page has no message and no async left. Never count renders. Wait for every page the test
    opened, as they share one database connection, and a read stopped inside a query ends that connection
    (`DBConnection.OwnershipError`).

## Which libraries are under test

CI tests against the **released** Mishka packages, a clone with `__extensions/` against the **unreleased** ones in that folder, so a green clone does not prove CI. What only a newer library has is asked for in one function, in the code and in the
test. A page offers nothing the library does not have.

## Speed

A site with a person in it costs some 18 ms and 28 queries, and the first use of an event in a run compiles it once, some 40 ms
(mishka_commerce). A test asks for the sites it needs and no more.

A slow test is a bug. Every task checks and fixes it:

- Run `mix test --slowest 10` on what the change touched; put the slowest list in the task report.
- A test over about 1 second, or a suite that got slower, is investigated before the commit: why
  (`async: false` without need, a sleep, a real HTTP call, a plugin started per test, a database
  set up per test, a large fixture, a compile in the test) and refactored to be fast.
- What made it slow, if it can come back, becomes a `FRICTION.md` row and then a check.
