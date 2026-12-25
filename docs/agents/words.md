# Words a person reads

The packages bring English alone, and the catalogue here translates them. The rule itself is at the end of this page.

- A module of this repo that shows text: `use Gettext, backend: MishkaCmsWeb.Gettext`, then `gettext/1,2` and `dgettext/2`. In a package it is
  `MishkaCmsCore.Gettext`, which speaks through this backend (`config :mishka_cms_core, :gettext_backend`).
- How a message is written (MessageFormat 2, plural forms, isolates), in which language a task or a job speaks, and how a number,
  a date or a list is formatted: the `mishka-localize-image` skill, `references/languages.md`. Here a text that leaves the page is
  the API's answer, a kept log line, a mail, a CSV cell or a name, and a test compares
  through a helper that takes the isolation marks off. A sandbox or a task starts with no language, so a test sets the one it
  needs.
- A message that counts takes the count as a number and never as `Localized.number/1`, and names what it counts with plural forms. Names with "4 more" behind them are `Bidi.named/2`.
- A task of a page is started with `MishkaGervaz.Messages.start_async/4`, or its words are English.
- A list is `Localized.list/2`, `Bidi.listed/1` or `Languages.names/1`, never `Enum.join/2` with a comma.
- **What the pages of the site say to a visitor from code** is a runtime word: name its key in one list and on the event
  `runtime:translations:used_keys`, or "Remove unused" deletes it (`mishka_commerce/lib/mishka_commerce/storefront/hooks/`).
- A text that is kept in the site from then on, as the first wording of a page, is `gettext_noop/1`
  said with `Localized.plain/3` inside `Languages.speaking/2`. The page that offers it says when it is still in English.
- Texts people typed that are joined on one line (an address, the parts of a name) go through
  a bidi helper, so an Arabic part does not turn its neighbours round.
- A permission name is written whole (`"admin:dashboard:runtime:page"`),
  never glued from pieces; a prefix is `{:under, prefix}`.
- Text declared at compile time (sidebar items, the installer's `extra`,
  settings): `gettext_noop/1`, translated where it is drawn.
- A refusal or an error a person reads is a translated sentence (`MishkaGervaz.Errors.translate_error/2`
  for Ash errors), never `inspect/1` or an exception's text.
- Never a literal string in a template, a flash or a notice.
- **English in the code.** No text in another language, and no map of texts by language, stands in `lib`. The other languages are the
  catalogue in `priv/gettext/`, where `mix mishka_cms_core.gettext.collect` gathers the messages of every installed package.
- A test that needs a translated word writes it itself. A gettext message with no translation begins with `[es] ` in a test.

## The rule

Hard rule 17 in full. **Every word a person reads goes through gettext, the CMS's way**: no literal string in a
template, a flash or a notice, and never `inspect/1` or an exception's text for a refusal: it is a translated
sentence. Messages are MessageFormat 2; text that is stored or leaves a page is
`MishkaCmsCore.Localized.plain/3`; a permission name is written whole.

## Words of the host that need care

- **The install wizard** speaks before there is a site or a setting: to somebody who has never seen the CMS. No word of ours without what it
  means.
- **An error page, the offline page and a refused sign-in** say what the person can do, and nothing of why it failed.
- `test/mishka_cms/refusal_messages_test.exs`, `record_labels_gettext_test.exs` and `gettext_literal_braces_test.exs` beside it hold the
  words of the core and the extensions too.
