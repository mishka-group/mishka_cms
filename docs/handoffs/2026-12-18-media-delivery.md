# Media delivery in the host

The endpoint runs the uploads gate, then `MishkaCmsCore.Runtime.Media.Delivery` when available, then the existing static and image fallback plugs. The host has no S3 dependency by default.

## Verify both package choices

Use a fresh checkout and a separate test database for each configuration. Set `MIX_ENV=test` for all commands.

1. For the locked release, set `MISHKA_DEPS=hex` and run `mix deps.get --check-locked`.
2. For the new provider, put [Core #226](https://github.com/mishka-group/mishka_cms_core/pull/226) in `__extensions/mishka_cms_core`. Unset `MISHKA_DEPS` and run `mix deps.get`.

In each checkout, run `bash .github/scripts/generate_migrations.sh review` once. Then run `mix test test/mishka_cms/plugs/uploads_gate_test.exs`. The locked release runs 16 cases. The two additional cases with Core #226 check stale copies, a missing provider and site access.

To test a private bucket, follow `guides/media-storage.md` in the Core checkout. Keep the local volume. A change to the default provider affects new records only.

## Release order

Publish Core with the [tokenizer fix](https://github.com/mishka-group/mishka_cms_core/pull/222) and media delivery first. The 0.0.9 editor needs LiveView 1.2.16, which has three open advisories. Before merging the host, remove the temporary LiveView ceiling, update the host lock and run `MISHKA_DEPS=hex mix ci`. Apply the media migration before starting the updated host.
