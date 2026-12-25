# Mishka CMS host: handbook index

Short pages for people and agents. Each one stands on its own, names the file it describes, and says
whether it is current.

| Page | Holds | Status |
|---|---|---|
| [../AGENTS.md](../AGENTS.md) | the agent rules: tenants, hard rules, the loop, testing, PRs | current |
| [contracts.md](contracts.md) | fixed shapes: task report, commit, PR, issue, handoff | current |
| [guardrails.md](guardrails.md) | every check, the tool that runs it and what it catches | current |
| [../FRICTION.md](../FRICTION.md) | the guesses log and what catches each one now | current |
| [../GLOSSARY.md](../GLOSSARY.md) | the words this project uses | current |
| [adr/](adr/) | one decision per file | current |
| [handoffs/](handoffs/) | one file per finished task; the newest is the handoff | current |
| [STRUCTURE.md](STRUCTURE.md) | all our repos and what each is for, and the tree of this one | current |
| [REVIEW.md](REVIEW.md) | what matters in a review here | current |
| [the `mishka-code-design` skill](../.claude/skills/mishka-code-design/SKILL.md) | how Mishka code is written | current |
| [the `verify` skill](../.claude/skills/verify/SKILL.md) | see a change working as a person would | current |
| [../TODO.md](../TODO.md) | known gaps | current |
| [../SECURITY.md](../SECURITY.md) | how to report a security problem | current |
| [../README.md](../README.md) | what a person gets, how to install | current |
| [../.github/CI.md](../.github/CI.md) | the shared CI and release workflows of every Mishka repo | current |

## Principles

[principles/README.md](principles/README.md): how we write Elixir in any project, one topic a page: simplicity, libraries, style, data,
errors, processes, telemetry, testing and performance.

## Guides

| Guide | About |
|---|---|
| [agents/working.md](agents/working.md) | clones, tests, browser checks, code to copy, known gaps |
| [agents/words.md](agents/words.md) | words a person reads |
| [agents/ash.md](agents/ash.md) | the repo, the migrations, the queues, the config of Ash |
| [agents/generators.md](agents/generators.md) | Igniter, macros, DSLs |
| [agents/extension-wiring.md](agents/extension-wiring.md) | the boot order, the router, how an extension is loaded |
| [agents/visitor-pages.md](agents/visitor-pages.md) | how a visit is answered |
| [agents/events-and-plugins.md](agents/events-and-plugins.md) | the events the host fires |
| [agents/testing.md](agents/testing.md) | the test harness |
| [agents/domain.md](agents/domain.md) | glossary and decisions, how to use them |
| [agents/insider.md](agents/insider.md) | watching a running node |
| [agents/recon.md](agents/recon.md) | one question to a running node, the calls of a function |
| [agents/debugging-tools.md](agents/debugging-tools.md) | which tool for which problem |
| [agents/issue-tracker.md](agents/issue-tracker.md) | GitHub issues |
| [agents/triage-labels.md](agents/triage-labels.md) | labels |

## Decisions, guides, history

- [adr/README.md](adr/README.md): the decisions; the template is [adr/adr-template.md](adr/adr-template.md).
- [artifacts/README.md](artifacts/README.md): illustrated guides; none yet.
- [handoffs/README.md](handoffs/README.md): how a handoff is written. Newest first:
  [media delivery in the host](handoffs/2026-12-18-media-delivery.md),
  [the install wizard takes international domains](handoffs/2026-12-18-installer-idna.md),
  [installer choices are parts on `installer:seed`](handoffs/2026-11-26-installer-seed-parts.md),
  [agent rules for the host](handoffs/2026-11-23-agent-rules.md).
