# Events the host fires

An extension point is a `mishka_installer` event. The host has no plugin of its own: it fires, and the core and the extensions listen. The
events of the core, and how a plugin is written, are in `mishka_cms_core/usage-rules/events.md` and
`mishka_cms_core/docs/agents/writing-a-plugin.md`.

## The events

**changes** means the answer takes the place of what was handed; **told** means nothing is read back.

| Event | When | Payload |
|---|---|---|
| `RootHtml.MetaTags`, `RootHtml.ExternalAssets` | changes: HTML at the start and the end of the page's `<head>` | `%{html: "", assigns}` |
| `RootHtml.InlineScript` | changes: a script in the `<head>` | `%{js: nil, assigns}` |
| `RuntimeLive.OnMount.BeforeMount` | told, before a page mounts | `[params, session, socket]` |
| `RuntimeLive.OnMount.AclAfterCompile`, `RuntimeLive.HandleParams.AclAfterCompile` | changes: whether the person may open the page | what the check of permission answered |
| `RuntimeLive.OnMount.BeforePathTransform`, `RuntimeLive.HandleParams.BeforePathTransform` | changes: the address a page is looked for by | `%{path, site}`, the path in pieces |
| `RuntimeLive.OnMount.AfterCompile`, `RuntimeLive.OnMount.Return` | changes, as a page mounts | the socket; what `mount/3` returns |
| `RuntimeLive.HandleParams.BeforeAllParams`, `RuntimeLive.HandleParams.BeforeParams` | told, before the address is read | `[params, url, socket]` |
| `RuntimeLive.HandleParams.AfterCompile` | changes, when the address was read | the socket |
| `RuntimeLive.OnRender.BeforeRender`, `RuntimeLive.OnRender.AfterCompile` | changes, round a render | the assigns; what was rendered |
| `RuntimeLive.HandleEvent.BeforeEvent`, `RuntimeLive.HandleEvent.AfterCallEvent`, `RuntimeLive.HandleEvent.ReturnCallEvent` | changes, round an event of a page | the assigns; the answer; the socket |
| `RuntimeLive.HandleInfo.BeforeInfo`, `RuntimeLive.HandleInfo.AfterCallInfo`, `RuntimeLive.HandleInfo.ReturnCallInfo` | changes, round a message to a page | the same |
| `RuntimeLive.RuntimeLayout.BeforeLayout` | told, before the layout is drawn | the assigns |
| `RuntimeLive.RuntimeLayout.AfterCompile` | changes: what the layout drew | the rendered layout |
| `RuntimeLive.OnMount.AfterCompileError`, `RuntimeLive.HandleParams.AfterCompileError`, `RuntimeLive.OnRender.AfterCompileError`, `RuntimeLive.HandleEvent.AfterCallEventError`, `RuntimeLive.HandleInfo.AfterCallInfoError`, `RuntimeLive.RuntimeLayout.AfterCompileError` | told, when that step failed | the reason |
| `runtime:page:visitors_only_redirected`, `runtime:page:signed_in_only_redirected` | changes: where a page that is not for this person sends them | the socket; `meta` has `site_id`, `path` |
| `ErrorHTML.Render.BeforeRender` | changes, before an error page | `%{conn, status_code, template}` |
| `ErrorHTML.Render.BeforeCompile` | changes: which error page | `%{path, site, status_code}` |
| `ErrorHTML.Render.AfterCompile` | changes: what it drew | `%{conn, content}` |
| `ErrorHTML.Render.CompileError` | changes: the plain message | `%{error, template, fallback}` |
| `web:request:site_unavailable`, `web:request:offline_page` | changes: the answer of a site that is offline | `conn`; `meta` has the state and the site |
| `web:request:upload_unavailable`, `web:request:preview_unavailable` | changes: the answer of a file or a preview that is refused | `conn`; `meta` says why |
| `web:live:preview_unavailable` | told, when a live preview is refused | `%{site_id, state, resource}` |
| `api:socket:site_unavailable`, `api:socket:no_tenant_refused` | told, when a GraphQL socket is refused, or asked for no tenant where it may not | `%{site, state, actor}`; `%{site}` |

## How one is fired

- `Hook.call(name, payload)` reads the answer, `return: false` tells. When a plugin raises, the answer is what was handed, so a gate
  gives `cannot_run:` and `raised:` with its refusal: a failing plugin is never a yes
  (`test/mishka_cms_web/live/runtime_events_cannot_run_test.exs`).
- These run on every visit. Hand over what is already read, and never add one inside a loop.
- What comes back is another package's: check its shape, and go on with your own when it is wrong.
- Never hand over a secret, and put no payload in a log: it may hold a visitor's data.

## A new event is done when

1. nothing of the core fires already at that place: search `usage-rules/events.md` of the core first;
2. its name is `<area>:<thing>:<what>`, and the moduledoc of the module that fires it has its payload;
3. it has its row above, which `test/mishka_cms/agent_files_test.exs` asks for;
4. a test fires it with a plugin (`MishkaCmsCore.Test.Installer.register!/3`), and one that may refuse has a test with
   `MishkaCms.Test.EventCannotRun`.

A name that went out is not changed and a key of its payload is not taken away: plugins we do not know listen to it.
