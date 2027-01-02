# Changelog for MishkaCms 0.0.4

### Features:
- A page drawn before its site's stylesheet was built gets it when its socket connects, too: the build is announced once, and a page that connected just after it stayed without styles until a reload
- A page drawn before its site had a script, on a first start or in a new container, asks for it at an address that answers once it is built, so its socket opens and brings the stylesheet without a reload. Nothing on such a page ran before. It needs the core after 0.0.10
- The image is healthy once `/_health` has answered 200, so a proxy that waits for it sends nobody to a new container whose sites are still being built; from then on a static file is enough, so one new site or a database that is away takes no other site offline. Its start period is five minutes
- The name of the session's cookie is an option, `config :mishka_cms, session_cookie:`, `_mishka_cms_key` unless set: two sites on two ports of one host share the browser's cookies, and opening one signed a person out of the other. `SESSION_SIGNING_SALT` and `session_options` in `config/runtime.exs` are gone: nothing read them
- Pages read their language through the Localize plugs and `Languages.speak`; a language written in another form is sent to the site's own address, and a language redirect never leaves the site
- The host's words are MessageFormat 2, with plural forms and bidi isolates
- The install wizard lists languages in the reader's alphabet
- The host runs the media queue and sends a picture variant that is not made yet to its original
- The code box highlights Lua and JSON, completes from a list its field hands it, draws the server's findings as lint marks on their lines, and `goToLine` takes Show it to a finding's line; a light code box reads dark on white
- The code box has a `template` mode for texts with `{{...}}` values: a value stands out, the field's values are offered only after `{{`, a picked one closes its braces once, and the words around them are not treated as code. A JSON box marks the line where its text is broken, as it is typed
- The code box marks the part of a line a finding of the server names, as an error or a warning; Escape that closes its list of completions, or a box shown full screen as a popover, no longer also closes the window around it; and a screen reader says the box by its field's label and note
- A notice stays while the pointer is on it and leaves its full time after the pointer goes
- The site's catalogue holds the current words of the core, the builder, Blog, Document and MishkaGervaz
- `ex_money` does not auto-start the exchange rate service
- The image builds on Erlang/OTP 29.1.3 and Debian trixie-20261123
- The install wizard takes an international domain and email (`bücher.de`) and stores them in ACE form (`xn--bcher-kva.de`), refuses a malformed name with a sentence that says what is wrong, offers the sender in ACE form and shows the finished site's name in Unicode where that is safe
- The repo installs the Postgres extensions every installed extension declares, so Knowledge gets pgvector with none named here; needs mishka_cms_core 0.0.10
- The runtime Docker image has `poppler-utils`, so Knowledge can read PDF files
- The JSON:API and its OpenAPI spec hold every installed extension that declares one, so an extension's routes answer once it is installed, with nothing named in the host
- An extension can read the bodies of its own addresses before the host's JSON parser: `config :mishka_cms, body_parsers: [MyExtensionWeb.BodyParser]`, so a body that is not JSON, or too big, gets the extension's answer and not a plain 400

### Bug fixes:
- `mix setup` and the README's "Get started" run `mix copy_js_assets` before they build the assets: on a new machine the admin had no icons, and the sample data logged `Could not resolve "./boot"`
- The core's caches start before Oban, so no job starts before the settings are loaded, and a job that ends while the server stops, as at each deploy, still has them: it failed at its first setting, after its work was done
- A live navigation asks `MishkaCmsCore.Runtime.LocaleRouting.target/3`, so `/en//evil.com`, `/en/\evil.com`, `/en/%5Cevil.com` and `/en/%2F%2Fevil.com` stay on the site, query kept, on a fresh load and on a live navigation
- A notice's clock restarts only for new words, so a page that patches often no longer keeps an error up for minutes
- A prefix written in `{:under, prefix}`, an extension's own area, is read as a prefix in the permission check and not as a name the install must create
- A stored script tag in a page's head is dropped at render
- Security: the lock takes `mint` 1.12.1 and the newest releases, clearing the Hex advisories
- An uploaded file is cached for the site's time on Settings → Media (`MishkaCmsCore.Runtime.Media.CacheControl` before the uploads `Plug.Static`, 300 seconds by default), with its ETag; share cards and icons stay immutable
- Security: `ash` 3.43.0 and `ash_json_api` 1.9.0, with their safety fixes
- Security: `phoenix_live_view` 1.2.18, which the core's authoring tokenizer works with, clearing the LiveView advisories
- Every requirement names the newest minor: `mishka_cms_core` 0.0.10, `mishka_gervaz` 0.0.16, `mishka_cms_builder` 0.0.5, `mishka_blog` and `mishka_document` 0.0.7, the four sign-in providers 0.0.7, sobelow 0.20 and vix 0.46; earmark_parser 1.4.49 is in `mix.lock` and the unused comeonin is out of it; bcrypt_elixir 4.0 and igniter 0.9 are overrides here until ash_authentication and igniter_css allow them
- Security: the log no longer holds the address of a private link, such as a password reset or a magic link: a request whose route or page captures `:token` writes no line (`MishkaCmsWeb.RequestLog`)
- `tailwind` is 0.5.3 or later: GitHub sends a longer chain of certificates now, and 0.5.2 refused it (`max_path_length_reached`), so an install or a build without the cached binary could not download Tailwind

# Changelog for MishkaCms 0.0.3

### Features:
- The install wizard lists every `installer:seed` plugin as a collapsed row that opens to its parts, required ones locked; the dev seeds step lists the `dev:seed` plugins, the core's locked on
- The dev and stress seed scripts run every dev part declared on `installer:seed` and `dev:seed`
- The site translates every installed package's words in its own `priv/gettext`, and names its Gettext catalog once; MishkaGervaz and MishkaSlug follow it
- Every extension's declared Oban queues join the host's
- The host runs Ash's `:ash_signals` compiler
- The endpoint's parsers keep a webhook's raw body for its signature check
- A page rewritten by a redirect rule is served at the address asked for, a gone (410 or 404) rule draws the site's error page with its status, and when a page's record is missing the next page the address matches is tried before the 404. WordPress addresses keep working
- Every extension's API routes (`extension_routes(:api)`) are mounted before the page catch-all: the site its host names, the install and offline gates, no CSRF check and no sign-in. The Blog's RSS, Atom and JSON feeds are served there (`/feed`, `/feed/atom`, `/feed.json`), and a site with the Blog switched off answers them 404
- `GET /_health` answers first, on any host and over plain http, so a deploy can wait on it
- A site's head code (analytics, verification, fonts) is drawn on its public pages with the response's nonce, and follows live navigation. Admin and editor pages never get it
- Scheduled Blog posts go out at their time: the Oban crontab runs the Blog's scheduled-post worker every minute
- A page's preview can show a state only a preview may show (`?preview_state=`, for example a form's Confirmed state), and a record sample in another language draws the preview in that language when the site publishes in it
- The content editor keeps and inserts tables
- An error page that fails to draw for a visitor is kept for its status, until it is drawn again

### Bug fixes:
- A reload of the install wizard returns to the same step with every answer but the password kept in the tab; the settings step keeps an edited site title and from address across Back and Next; Next on the components step shows a spinner while the kits load
- A signed-in visitor on a sign-in page goes on to its signed `return_to`, else home
- A tab whose socket the server cut, such as one signed out in another tab, reloads within two seconds
- In dev, the mailbox viewer and LiveDashboard carry the page's CSP nonce, and the assets watcher reloads open tabs only when a rebuilt stylesheet or script changed
- A page with no layout is drawn bare, exactly the markup its author wrote, on the published page and in the preview as on the editor's canvas: `RuntimeLive.default_layout/1` adds the flash group and no padded `max-w-4xl` frame, and the author sets a width by wrapping the content in a section, for example `max-w-4xl mx-auto`
- The new-tab draft preview opens at once under a "Building preview…" overlay and builds its stylesheet on every open, from the draft as it is, its own Custom CSS included, with the layout's head tags as the live page has them. The preview's Content-Security-Policy stays strict: no `'unsafe-inline'` for scripts or style elements
- A release's shell padding no longer loses to a site's own `px-4`: the image writes the shell's class list with Tailwind's own scanner
- The live socket hands a page its visitor's user agent, so the Blog leaves a bot's view uncounted
- The search select in the admin's forms answers ArrowDown and Enter as it should, because the admin registers Mishka Gervaz's hooks
- An error raised before the site is known shows the error page of the site its Host header names, only while that site is open and serves pages, in its first language; a site with no error page falls back to Phoenix's page with one short warning
- An error page that raises as it is drawn, or does not compile, answers the plain message with the status the request had and one short warning; an offline page that raises answers the built-in page the same way, and only the error page's own template is drawn inside that boundary
- Only a site with no Error Page is logged as having none, and the warning of an error page that raises an ArgumentError says which argument, on one short line
- A page and the GraphQL socket answer on their site's host in capital letters or with the root's dot
- The duration of an error page is told apart by site, status and outcome
- `/favicon.ico` of a site with no favicon answers the core's bundled Mishka mark (`image/png`, kept an hour) in place of a 404
- Security: the image runs on Debian trixie-20261104 and runs `apt-get upgrade` at build time, so it carries the zlib, glibc and apt fixes published after the base image was cut
- The image uses `wget` instead of `curl` for its health check (Coolify's own check tries curl, then wget), so curl and the libraries it pulls in stay out of the image
- The Phoenix packages copied for the runtime JavaScript build carry their real versions in `package.json`, so an image scanner no longer reports `phoenix_html` 1.0.0
- Security: `phoenix` 1.8.17 and `phoenix_live_view` 1.2.15 (EEF-CVE-2026-128361, EEF-CVE-2026-129344 and EEF-CVE-2026-126334), `bandit` 1.15 and `jose` 1.11.13
- The copy button of the installer and of every page that uses the `CopyToClipboard` hook keeps its size and its icon when it is pressed: the hook marks the button `data-copied` for a moment and no longer writes "Copied!" over its content, so a render that lands meanwhile cannot fight it. A page shows the copied state with Tailwind's `data-[copied]:` or `group-data-[copied]:` variants, and the installer's failed-URL button turns green while copied. A copy the browser refuses leaves the button as it was

### Refactors:
- The host no longer lists `ash_slug` (the CMS slugs with `mishka_slug`)
- The host takes `mishka_cms_core` 0.0.6, `mishka_cms_builder` 0.0.1, `mishka_blog` 0.0.3, `mishka_document` 0.0.3, `mishka_gervaz` 0.0.12, `mishka_installer` 0.1.17, `guarded_struct` 0.1.11 and the four sign-in extensions at 0.0.3
- The image and CI use Bun 1.4.5
- The editor runs TipTap 3.35.0, and every dependency is at its latest release, including `ash` 3.37.7, `ash_postgres` 2.16.0, `ash_authentication` 5.0.0-rc.18, `swoosh` 1.30, `postgrex` 0.23.0, `mishka_gervaz` 0.0.10, `mishka_installer` 0.1.16 and `guarded_struct` 0.1.10
- The CI, release and dependency-update workflows are shared by the Mishka repositories, and a new package release opens one rolling `deps/mishka` pull request here
- Every dependency is at its latest release: `ash` 3.38.1, `igniter` 0.8.6, `color` 1.0.0, `image` 0.74.0, `eqrcode` 0.3.0, `lazy_html` 0.1.16 and `db_connection` 2.10.3, and `sweet_xml` leaves the lock because `image` no longer pulls it in. `assent` and `bcrypt_elixir` stay behind, as `ash_authentication` pins them
- The admin's JavaScript is on the newest npm releases, installed with bun: `@codemirror/commands` 6.11.2, `@codemirror/view` 6.44.0 and, for its tests, `vitest` 5.1.2. The lock carries `localize` 1.10.0 as Hex serves it since it was republished

### Dependencies:
- MishkaGervaz 0.0.14, MishkaSlug 0.0.4, MishkaCmsCore 0.0.8, MishkaCmsBuilder 0.0.3, MishkaBlog 0.0.5, MishkaDocument 0.0.5 and the Slack, Google, GitHub and Discord sign-in providers 0.0.5
- Security: Ash 3.39.1 or later and AshAuthentication 5.0.0-rc.19 or later, which carry the fixes for EEF-CVE-2026-135701, EEF-CVE-2026-126333, EEF-CVE-2026-137159, EEF-CVE-2026-139967 and EEF-CVE-2026-128360; Assent 0.4.0

# Changelog for MishkaCms 0.0.2

### Features:
- The visual editor is a package of its own. The host installs `mishka_cms_builder` 0.0.1-alpha.4 and `mishka_cms_core` 0.0.4 from Hex, imports the admin and editor hooks from their packages, and starts the runtime through the core's supervision API
- A reader is told when the open page changed because its layout or a component it draws was rebuilt
- The release workflow publishes a demo image to GHCR and a GitHub release for a tag, and the demo image is `ghcr.io/mishka-group/mishka_cms-demo:0.0.2`

### Bug fixes:
- The editor's canvas follows its rebuilt CSS, registers the site's runtime hooks on the admin's socket, and shows a page's preview framed and typeset as the published page is
- The editor's strict checks raise in the host's development and test runs
- Security: `phoenix_html` 4.4.0, `bandit` 1.14.1 (EEF-CVE-2026-116078) and `jose` 1.11.13 (8 advisories)

### Refactors:
- The release runs on Erlang 29.1.2 and Elixir 1.20.5 with the temporary OTP 29.0.5 pin removed, and the Docker image builds on Elixir 1.20.5 and lets the libraries download their own NIFs
- `igniter_js` is 0.5.2 and `tailwind` is 0.5.2 or later, and every dependency is at its latest release
- Every Mishka package is at its latest release: `mishka_blog`, `mishka_document` and the four sign-in providers 0.0.2, `mishka_gervaz` 0.0.3 and `mishka_installer` 0.1.15
- Dependencies are audited with `hex.audit` and `deps.audit`, the workflows use a read-only `GITHUB_TOKEN` where they never write, Dependabot runs weekly, and the Credo and Sobelow findings are fixed or listed with their reasons

# Changelog for MishkaCms 0.0.1

Initial release.
