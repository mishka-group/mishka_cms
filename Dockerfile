# syntax=docker/dockerfile:1

# THE MISHKA PACKAGES COME FROM HEX. mishka_cms_core, mishka_blog, mishka_document, mishka_gervaz
# and the four mishka_cms_auth_* sign-in providers are fetched by `mix deps.get` at the versions
# mix.lock pins (mix.exs, `mishka_dep/2`); the `__extensions/` checkouts a developer has are not in
# the build context (.dockerignore). The one git dependency left, heroicons, is a public GitHub
# repository, so the build needs no GitHub token and takes no build secret.
#
# Builder and runner images come from Docker Hub. Debian rather than Alpine, to avoid the DNS
# resolution problems musl has in production.
#
#   - https://hub.docker.com/r/hexpm/elixir/tags?name=1.20.5-erlang-29.1.3  build image
#   - https://hub.docker.com/_/debian/tags?name=trixie-20261123-slim        release image
#   - https://hub.docker.com/r/oven/bun/tags?name=1.4.5                     bun binary
#
# The newest Elixir and Erlang/OTP releases, on the newest snapshot of Debian's current stable
# (trixie) hexpm builds them for — the same pair as .tool-versions, which developers and CI run;
# change both together. DEBIAN_VERSION MUST be the same snapshot for both stages: the NIFs compiled
# in the builder (bcrypt_elixir, picosat_elixir, lazy_html) link against its glibc and libssl. The
# release ships the builder's ERTS, so the newest OTP patch release is what a running server gets
# its erts, ssl and public_key fixes from.
ARG ELIXIR_VERSION=1.20.5
ARG OTP_VERSION=29.1.3
ARG DEBIAN_VERSION=trixie-20261123-slim
ARG BUN_VERSION=1.4.5

ARG BUILDER_IMAGE="docker.io/hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="docker.io/debian:${DEBIAN_VERSION}"
ARG BUN_IMAGE="docker.io/oven/bun:${BUN_VERSION}"

FROM ${BUN_IMAGE} AS bun

FROM ${BUILDER_IMAGE} AS builder

# A C toolchain for the NIFs, git for the git dependencies.
RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential git ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# bun, because `mix assets.setup` runs `bun install` in assets/ (mix.exs). Copied from the official
# image: pinned, amd64 and arm64, nothing piped into a shell.
COPY --from=bun /usr/local/bin/bun /usr/local/bin/bun

WORKDIR /app

RUN mix local.hex --force \
    && mix local.rebar --force

ENV MIX_ENV="prod"

COPY mix.exs mix.lock ./

RUN mix deps.get --only $MIX_ENV

RUN mkdir config

# Compile-time config before deps.compile, so a config change recompiles the dependencies.
COPY config/config.exs config/${MIX_ENV}.exs config/
RUN mix deps.compile

# The JS dependencies and the two asset binaries. package.json and bun.lock first, so a change under
# assets/js does not reinstall node_modules. `assets.setup` is bun install --frozen-lockfile, then
# tailwind.install and esbuild.install (mix.exs), so a bun.lock that disagrees with package.json
# fails the build instead of resolving silently.
COPY assets/package.json assets/bun.lock assets/
RUN mix assets.setup

# priv carries the migrations (priv/repo/migrations) and the snapshots they were generated from
# (priv/resource_snapshots). They are YOURS: they follow the extensions your copy loads (`ash_domains`
# in config/config.exs), so this repository does not keep them in git. You generate them with
# `mix ash.codegen <name>` and commit them to your copy, and the image takes what is committed. The
# guard before `mix release` below fails the build when they are missing or out of date.
COPY priv priv
COPY lib lib
COPY assets assets

# Stage the JS the RUNTIME compiler bundles per site (js, vendor, sortablejs, the heroicons plugin)
# into priv/static/temp/js_assets. BEFORE assets.deploy: `mix admin_css` needs the heroicons plugin
# from that folder, or every dashboard icon renders as an empty box. It is a task of this project,
# so Mix compiles the application here; `mix compile` below is then a cache hit.
RUN mix copy_js_assets

RUN mix assets.deploy

RUN mix compile

# Write the RUNTIME SHELL's classes (the `components/` tree and `RuntimeLive`) to
# priv/static/temp/shell_classes.txt, with Tailwind's own scanner (@tailwindcss/oxide, which
# assets.setup installed). A release ships no .ex files, so a site's runtime Tailwind run reads this
# list in their place. It is NOT the whole app: the dashboard and the marketing pages are in
# admin.css and public.css, built by `mix admin_css` inside assets.deploy above.
RUN mix compile_static_css

# THE MIGRATIONS GUARD. Without a migration `bin/migrate` has nothing to run and the server starts
# on an empty database, so a build with none fails here instead of at the first request. `mix
# ash.codegen --check` fails when the resources (the extensions this build loads, and any change
# to them) describe a schema that the committed migrations and snapshots do not: after a package
# upgrade, say. Neither needs a database. It runs before runtime.exs is copied, which is what keeps
# the build from needing DATABASE_URL.
RUN <<'EOF'
set -eu
found=0
# The glob skips .formatter.exs, which is not a migration, and stays as written when nothing matches.
for migration in priv/repo/migrations/*.exs; do
  if [ -e "$migration" ]; then found=1; fi
done
if [ "$found" -eq 0 ]; then
  cat >&2 <<'MESSAGE'

ERROR: priv/repo/migrations holds no migration, so this image would start on an empty database.

The migrations belong to your copy of Mishka CMS, because they follow the extensions it loads
(ash_domains in config/config.exs). Generate them and commit them, then build again:

    mix ash.codegen <name>
    git add priv/repo/migrations priv/resource_snapshots

MESSAGE
  exit 1
fi
if ! mix ash.codegen --check; then
  cat >&2 <<'MESSAGE'

ERROR: the resources have changed since the migrations in priv/repo/migrations were generated.

Generate the new migration and commit it with its snapshots, then build again:

    mix ash.codegen <name>
    git add priv/repo/migrations priv/resource_snapshots

MESSAGE
  exit 1
fi
EOF

# Changes to config/runtime.exs don't require recompiling the code.
COPY config/runtime.exs config/
COPY rel rel
RUN mix release

# ---------------------------------------------------------------------------------------------
FROM ${RUNNER_IMAGE} AS final

# libncurses6, the one trixie ships. libsctp1 because Erlang 29 opens it at boot and logs an ESOCK
# warning on every start without it. wget is for the HEALTHCHECK below and Coolify's own health
# check, which tries curl, then wget; wget pulls in far fewer libraries than curl.
# `apt-get upgrade` takes the Debian security fixes published after the base image was cut, so a
# rebuild is enough to pick them up.
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends \
       libstdc++6 openssl libncurses6 libsctp1 locales ca-certificates wget poppler-utils \
    && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen \
    && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8

WORKDIR "/app"

# mishka_data is MISHKA_DATA_DIR's default (config/runtime.exs) and the mount point for its volume:
# Mnesia, the installer's store, the CLDR and Chelekom caches and every uploaded file (`static/`).
# Created here and owned by the release user, so a named volume initialised from it is writable by
# `nobody` and Mnesia can start. A bind mount needs the same ownership on the host (uid 65534).
RUN mkdir -p /app/mishka_data && chown -R nobody:root /app

ENV MIX_ENV="prod"
ENV MISHKA_DATA_DIR="/app/mishka_data"

COPY --from=builder --chown=nobody:root /app/_build/${MIX_ENV}/rel/mishka_cms ./

# The Tailwind and esbuild binaries the RUNTIME compilers build each site's CSS and JS with. Without
# Mix they are looked up under `_build/` of the working directory, which `bin/server` makes /app/bin;
# shipping the builder's copies saves every cold start a download from github.com and
# registry.npmjs.org, and a boot with no egress still compiles sites.
COPY --from=builder --chown=nobody:root /app/_build/tailwind-* /app/bin/_build/
COPY --from=builder --chown=nobody:root /app/_build/esbuild-* /app/bin/_build/

USER nobody

EXPOSE 4000

# READY ONCE, THEN ALIVE. A new container is healthy when `/_health` first answers 200: its sites are
# loaded and their stylesheets and scripts built, so a proxy that waits for it sends no visitor to a
# page without them. A CMS that is not installed has no site to build and answers 200 after its boot.
# From then on it is asked for a static file only. `/_health` is 503 again while a new site builds its
# first bundles, or while the database does not answer, and one site must not take the others off the
# proxy. The mark is in /dev/shm, which starts empty each time the container does.
#
# Both answer on `localhost`, over plain http and for no site. A probe that fails in the start period is
# not counted, and the first one that passes ends it, so its length only leaves a slow first build time.
HEALTHCHECK --interval=30s --timeout=5s --start-period=300s --retries=3 \
  CMD url="http://localhost:${PORT:-4000}"; \
    if [ -e /dev/shm/mishka_ready ]; then wget -q -O /dev/null "$url/fonts/fonts.css" || exit 1; \
    else wget -q -O /dev/null "$url/_health" || exit 1; touch /dev/shm/mishka_ready || true; fi

# Migrations are NOT run here on purpose (ROADMAP_DISTRIBUTED_CMS.md, phase 1): run
# `/app/bin/migrate` as the deploy's pre-start command, then start.
CMD ["/app/bin/server"]
