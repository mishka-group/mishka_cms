# Handoff: the install wizard takes international domains (2026-12-18)

## Where things are

- Branch `feat/idna-installer-host`, from master at v0.0.4. It needs `mishka_cms_core` 0.0.10 (mishka-group/mishka_cms_core#225): CI fails until that is on Hex.
- `lib/mishka_cms_web/live/install_live.ex` is the only code file; the tests are in `test/mishka_cms_web/live/install_live_test.exs` under `international domains` (tagged `:slow`, run with `--include slow`).

## What the code does now

- The first step checks the domain with `MishkaCmsCore.Runtime.Idna.host/1` and shows `Idna.message/1` for a refusal (`xn--zz.com`, `ab--cd.com`, a scheme, a port).
- The first step's email and the settings step's sender are checked with `MishkaCmsCore.Mail.address/1`.
- `bootstrap_params/3` hands `Bootstrap.run/2` the ACE host and email.
- The offered `mailer.from` is `noreply@` the host in ACE form, with `.test` after a dotless host.
- The done screen writes the site's host through `Idna.display/1`.

## Gotchas

- A new worktree needs `.github/scripts/generate_migrations.sh <name>` before `mix test`.
- The host pins `phoenix_live_view` to 1.2.16 while core 0.0.10 needs 1.2.18: the pin is lifted in the release wave, not here.
