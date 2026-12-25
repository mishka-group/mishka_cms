# How a visit is answered

Every page a visitor sees is a row of the site, made of blocks its owner edits. The host serves it and writes none. The rows, the
compiling and the caches are the core's (`mishka_cms_core/docs/agents/visitor-pages.md`); this page is the way of a request through this
repo.

## A page

1. The endpoint, then the `:browser` pipeline: `InstallGate`, the site by its host, the person of that site, `MaintenanceGate`, the language.
2. `MishkaCmsWeb.RuntimeLive.mount/3` finds the site and the person again for the socket.
3. `handle_params/3` finds the page by the path. A page the person may not open, or whose record is not there, answers as an address that
   does not exist. An address no page has is asked of the redirects, then of the moved pages.
4. It reads what the page shows, once, then the frame, then the head (`MishkaCmsCore.Runtime.PageSource`, `SiteLayout`, `Seo`).
5. The compiled module of the page draws, inside the layout of the site.

The moduledoc of `RuntimeLive` has every assign a page is given and the events on the way.

## The others

| What | Where |
|---|---|
| an error page of the site | `controllers/error_html.ex`, inside one boundary ([../adr/0001-error-pages-one-boundary.md](../adr/0001-error-pages-one-boundary.md)) |
| a site that is offline | `MishkaCms.Plugs.MaintenanceGate`: the site's offline page, or the plain one; the sign-in pages stay open |
| an uploaded file | `MishkaCms.Plugs.UploadsGate`: only while its site is up |
| a draft | `MishkaCmsWeb.DraftPreviewLive`, by its private link, on the site's own address |
| the first install | `MishkaCmsWeb.InstallLive` |

## What must stay true

- **Hard rule 25: a public page is kit components on a CMS page**, never a LiveView here nor a controller that draws HTML.
- A page is fast: count the queries a change adds (`test/mishka_cms_web/live/page_queries_test.exs` holds them), and read a row once for a
  visit.
- What an author or a plugin wrote may fail. It ends as that page's error, never as another page's, another site's or the boot's.
- A live visit keeps its place when the site is built again: the banner offers the new page (`assets/js/update_banner.js`).
- A socket is asked again what the request was asked: the site, whether it is up, the person's permission.
- A page the person may not open and a page that never was answer the same.
- A link that leaves the page's own `live_session` is an `href`, not a `navigate`.
