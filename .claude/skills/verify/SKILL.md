---
name: verify
description: See a change to Mishka CMS working as a visitor, a site admin or a master would, in a running CMS. Use it after a change to a page, a component, an action, a permission or a plugin and before saying it works, or when someone asks to run, try, check or show it.
---

# See it work

A green suite says the code does what its tests ask. This says a person can use it. Test data only.

## 1. A running CMS

This repo is the CMS. When one that runs this checkout is up already, and is yours to use, go to step 2. Otherwise, in your own
clone or worktree, with a database name and a port nobody else uses:

```bash
export DB_NAME=<a name of your own> PORT=<a free port>
mix deps.get && mix assets.setup
MIX_ENV=dev .github/scripts/generate_migrations.sh setup   # once: a clone has no migrations
mix dev_reset                        # drops and remakes $DB_NAME, never on a database somebody uses
mix copy_js_assets
mix run priv/repo/dev_seeds.exs
mix phx.server
```

To check the install wizard, leave the seed out: with no master and no site every address leads to `/install`.
A package you change with it is linked into `__extensions/`; that and its config lines are never committed.

## 2. Sign in

| Who | Where |
|---|---|
| owner of a site | `http://localhost:<port>/auth` |
| somebody with no permission | the site's `/auth` |
| a master | `http://localhost:<port>/auth?master_user=true` |

Their accounts and password are those of the dev seed, `lib/mishka_cms_core/dev/generator.ex` of `mishka_cms_core`. Write the
password nowhere.

## 3. Use what you changed

- A page of the site: open it signed out, signed in and on a second site; follow a link to another page and come back; change a block in
  the admin while it is open.
- The error page: an address that does not exist, on a site with an Error Page and on one without.
- The offline gate: switch a site off, then open a page, a file, its sign-in page and a tab that was open already.
- A draft: its private link, in a browser with no session, and on another site's address.
- The wizard: every step, back and forth, a reload in the middle, a bad domain.
- The admin's browser code: the text editor, the code editor and drag and drop, after `mix copy_js_assets`.
- The two APIs, when their router or schema changed: `/api/json` and `/gql`, with and without a token.
- Do it wrong: an empty form, a bad value, the same link twice, a link changed by hand.
- Do it as a master on All sites and as a site admin, on a phone's width, on a second site.

## 4. One thing that must be refused

| Try | The answer |
|---|---|
| open `/admin/dashboard` signed out, and as somebody with no permission | the page does not open |
| open `/oban` as a site admin | it does not open |
| open `/install` on an installed CMS | not the wizard |
| open a page that asks a permission as somebody without it | the same answer as an address that does not exist |
| open a file of a site that is offline | not the file |

## 5. Show it

What you did and saw (a picture with its address), what was refused and with what sentence, the errors of the browser
console and server log or that there were none, and what you did not try. A wrong page is a finding even if your change
did not cause it: name it, fix it only when it is part of the task.
