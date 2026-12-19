# Media delivery in the host

The endpoint runs the uploads gate, then `MishkaCmsCore.Runtime.Media.Delivery`, then the existing static and image fallback plugs. The host has no S3 dependency by default.

## Verify

Use a fresh checkout and a separate test database. Set `MIX_ENV=test` for all commands.

1. Put [Core #226](https://github.com/mishka-group/mishka_cms_core/pull/226) in `__extensions/mishka_cms_core`, unset `MISHKA_DEPS` and run `mix deps.get`.
2. Run `bash .github/scripts/generate_migrations.sh review` once.
3. Run `mix test test/mishka_cms/plugs/uploads_gate_test.exs`.

To test a private bucket, follow `guides/media-storage.md` in the Core checkout. Keep the local volume. A change to a site's provider affects new records only.

## Release order

Publish Core with media delivery first, then bump the host's Core requirement and lock to that release in the same release wave and run `MISHKA_DEPS=hex mix ci`. The endpoint plugs `Media.Delivery` with no version check, so the host builds only against a Core that has it. Apply the media migration before starting the updated host.
