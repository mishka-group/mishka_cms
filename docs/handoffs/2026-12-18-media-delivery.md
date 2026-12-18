# Media delivery in the host

The endpoint runs the uploads gate, then `MishkaCmsCore.Runtime.Media.Delivery` when available, then the existing static and image fallback plugs. The host has no S3 dependency by default.

## Verify both package choices

1. With the locked Hex release, run `mix test test/mishka_cms/plugs/uploads_gate_test.exs`. Local files keep their existing behavior.
2. Put the checkout from [Core #226](https://github.com/mishka-group/mishka_cms_core/pull/226) in `__extensions/mishka_cms_core`. Unset `MISHKA_DEPS`, run `mix deps.get`, generate the test migrations and repeat the test. The two additional cases check stale copies, a missing provider and site access.
3. To test a private bucket, use Core's `guides/media-storage.md`. Keep the local volume. A change to the default provider affects new records only.

## Release order

Ship Core first. The published 0.0.9 editor depends on the old LiveView tokenizer. The host lock still has three LiveView advisories. Keep this draft on hold until a Core release includes the [tokenizer fix](https://github.com/mishka-group/mishka_cms_core/pull/222) and media delivery. Then remove the temporary LiveView ceiling, update the host lock and run `MISHKA_DEPS=hex mix ci`. Apply the media migration before starting the updated host.
