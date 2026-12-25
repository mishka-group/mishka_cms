# Guardrails

How this project keeps written code honest. The full gate is `MISHKA_DEPS=hex mix ci`; CI runs the
same steps as separate jobs (`.github/workflows/ci.yml`). Once per clone: `mix hooks`.

| Step | Tool | Catches |
|---|---|---|
| Dangerous git | `.claude/hooks/block-dangerous-git.sh` | push, hard reset, clean, forced branch delete by an agent. It matches text: the rule is what holds |
| Not to be undone | `permissions` in `.claude/settings.json` | a forced push, a lost stash, a Hex release, an edit of a generated migration, a read of a `.env` file; a PR merge asks |
| Push hook | `.githooks/pre-push` | says how far the branch is behind `master`, and that code changed with no test; it never stops a push |
| Commit hook | `.githooks/pre-commit`: `mix format --check-formatted` and `mix credo --strict` on the staged files | style and smells before they are committed |
| Audit | `mix hex.audit`, `mix deps.audit`, `mix deps.unlock --check-unused` | retired or vulnerable packages, unused locks |
| Compile | `mix compile --warnings-as-errors` | every warning |
| Format | `mix format --check-formatted` | style drift |
| Lint | `mix credo --strict` (with `jump_credo_checks`, `ex_slop`) | bugs, smells, patterns written by habit |
| Security | `mix sobelow --config` (reviewed findings in `.sobelow-skips`) | XSS, CSRF, unsafe config |
| Types | `mix dialyzer` (exceptions in `.dialyzer_ignore.exs`, each with its reason) | wrong shapes |
| Copies | `mix ex_dna --max-clones 0` | copied code |
| Tests | `mix test` | behaviour |
| JS | `bun run test` in `assets/` (vitest) | the editor's hooks |
| Licenses | `reuse lint`, by hand before a push; `.github/workflows/reuse.yml` runs only when somebody starts it | a file with no SPDX header or entry |

## Project checks

Rules no general tool knows, kept as tests in `test/mishka_cms/`. A `FRICTION.md` row seen twice
becomes one of these.

| Test | Keeps |
|---|---|
| `agent_files_test.exs` | `CLAUDE.md` and Copilot point to `AGENTS.md`; agent pages link only to files that exist; every `FRICTION.md` row says what catches it |
| `async_locale_test.exs` | no page starts work through Phoenix's own `start_async`/`assign_async` |
| `refusal_messages_test.exs` | every refusal a person reads is a translated message |
| `record_labels_gettext_test.exs` | every record label is in the gettext templates |
| `permission_names_test.exs` | permission names stay what the admin shows |
| `content_editor_engine_test.exs` | every TipTap package resolves to one version |
| `application_test.exs` | the order the host starts its children in |
| `plugin_events_test.exs` | every plugin the installed extensions ship is started and listens on an event that is fired |
| `form_group_spans_test.exs`, `form_picture_fields_test.exs`, `language_field_hint_test.exs` | the forms of the core and the extensions: columns, pictures from the media library, a hint beside each language field |
| `gettext_literal_braces_test.exs` | a word with a brace reads as it is written, in every language |
| `agent_files_test.exs` | also: the hard rules keep their number and name, every page under `docs/` is in the index, every ADR in its list, a page of `docs/principles/` at most 600 words |

A command that is refused goes to the owner, never to another spelling. The two rows for an agent match the text of a command: they
stop a slip, and branch protection on GitHub is what holds.

## Seeing the real state

- `mix cms.state <resource> <id> [--site <site_id>]`: one record and the records it belongs to, as
  text. It proves the data, not that a page shows it.
- A browser run proves the page: read its text and the server log, not only a screenshot.
