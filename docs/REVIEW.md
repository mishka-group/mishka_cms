# Reviewing a change to Mishka CMS

For a person or an agent who reviews. The rules a change follows are in [AGENTS.md](../AGENTS.md).

## Important

Report these first, and hold the change for them:

- **One site sees or changes another's data**: a read, a write, a count, an export, a job or a webhook without its
  site, or one that takes the site from what a browser sent.
- **A visitor learns what is not theirs**: a different answer, error or timing for something the site knows.
- **A site is down for one bad record**: a page, layout, error page or plugin that fails and takes the request, the boot or another site
  with it.
- **A site that is off, or a CMS that is not installed, answers as if it were open**: a gate passed by another address, a socket or a file.
- **Something happens twice, is lost, or goes on without the person it had to ask**, or money is spent past its budget.
- **A secret or personal data is written down**: personal data, a token or a key in a
  log, error, telemetry or job argument, or in the state or a message of a process, which a crash logs whole.
- **An action nobody guards**: no policy, `authorize?: false`, an internal action reachable without
  the check that lets only our own code in, a webhook applied before its signature is checked.
- **A job that does its work twice** when it runs twice, or loses a status changed while it ran.
- **A plugin that fails and is taken for a yes**: a gate that lets a call through when its plugin fails.
- **A final action without a confirm**: deleting cannot be undone.

## How

- Look twice at: a `bypass`, `authorize?: false`, a migration a resource change needs, a new Ash action.
- Each finding names the file and line, the input that breaks it, and what a person then sees; a rule of
  `AGENTS.md` or of the `mishka-code-design` skill is named by its number or heading.
- Skip: generated files (`priv/repo/`, `priv/resource_snapshots/`), copied skills in `.claude/skills/`.

- A claim names its file and line, and says what goes wrong for whom. One you could not confirm is a question.
- Leave out what `mix ci` checks, `mix.lock` and the usage rules at the end of `AGENTS.md`.
- At most five remarks on style, after everything else.
- Nothing important found is a good review: say what you checked.
