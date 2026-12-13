# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.StarterHomePageTest do
  @moduledoc """
  The page a first install answers `/` with, through `MishkaCmsWeb.RuntimeLive` and the real
  compiler: the `site-main` layout drawing the `site-header` and `site-footer` components around the
  home page, with the logo a file of the master site's media library that the endpoint really serves.

  `MishkaCmsCore.Install.StarterContentTest` asserts what is written; this asserts what a visitor
  gets. The installer's own run is `MishkaCmsCore.Install.BootstrapTest`'s.

  `async: false` — the install flag, `SiteState`, the settings cache and the routing table are
  process-global.
  """
  use MishkaCmsWeb.ConnCase, async: false

  @moduletag :capture_log

  import Phoenix.LiveViewTest
  import MishkaCms.Test.Factory

  alias MishkaCmsCore.Accounts.Permission
  alias MishkaCmsCore.Install.StarterContent
  alias MishkaCmsCore.Runtime.{Languages, Layout, Media, Page}
  alias MishkaCmsCore.Runtime.Compilers.Helpers
  alias MishkaCmsCore.Runtime.States.{SettingsState, SiteState, WebRunTimeMetaDataState}
  alias MishkaCmsCore.Settings
  alias MishkaCmsCoreWeb.ReturnTo

  require Ash.Query

  @password "Password123!"

  setup context do
    dir = Path.join(System.tmp_dir!(), "starter_home_#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    Application.put_env(:mishka_cms_core, :media_static_dir, dir)

    SiteState.clear()
    site = create_site!(name: "localhost", host: "localhost", active: true, master: true)

    SiteState.save(%{
      id: site.id,
      name: site.name,
      host: site.host,
      priority: site.priority,
      active: site.active,
      master: site.master
    })

    snapshot = SettingsState.snapshot()
    :persistent_term.put(:mishka_installed, true)
    Settings.put("cms.offline", false)
    WebRunTimeMetaDataState.delete_by_site(site.name)

    # THE BRAND THE USER TYPED, as the installer hands it in.
    report = StarterContent.seed!(site, brand: "Acme Docs", nav: Map.get(context, :nav, []))

    layout = Ash.get!(Layout, report.layout_id, action: :read_any, authorize?: false)

    home =
      Page
      |> Ash.Query.for_read(:read_any, %{}, authorize?: false)
      |> Ash.Query.filter(site_id == ^site.id and path == "/:lang")
      |> Ash.read_one!(authorize?: false)

    # PUT IN THE ROUTING TABLE the way a boot does, so `/` answers through the runtime.
    routes = [{layout, "Layout"}, {home, "Page"}]

    for {record, section} <- routes do
      :ok =
        WebRunTimeMetaDataState.save(%{
          id: record.id,
          site: site.name,
          path: record.path,
          title: record.name,
          created_at: DateTime.utc_now(),
          section: section,
          priority: 0
        })
    end

    on_exit(fn ->
      for {record, section} <- routes do
        WebRunTimeMetaDataState.delete(record.id)
        module = Helpers.module_name(record.id, site.name, section)
        :code.purge(module)
        :code.delete(module)
      end

      # THE COMPONENTS ARE BUILT BY THE FIRST RENDER, and named by the site and the row.
      for name <- ["site-header", "site-footer"] do
        module = Helpers.module_name(name, site.name, "Component")
        :code.purge(module)
        :code.delete(module)
      end

      WebRunTimeMetaDataState.delete_by_site(site.name)
      :persistent_term.erase(:mishka_installed)
      SettingsState.restore(snapshot)
      Application.delete_env(:mishka_cms_core, :media_static_dir)
      File.rm_rf(dir)
    end)

    [logo] = Ash.read!(Media, tenant: site.id, authorize?: false)

    %{site: site, logo: logo, layout: layout}
  end

  test "answers `/` with the layout's header and footer around the home page", %{site: site} do
    {:ok, _view, html} = live(on_site(), "/")

    refute html =~ "failed to render"

    # THE HEADER AND THE FOOTER: the layout's, with the name the user typed.
    assert html =~ "<header"
    assert html =~ "Acme Docs"
    assert html =~ "<footer"
    assert html =~ "Powered by"
    assert html =~ ~s(href="https://mishka.tools/sponsor")
    assert html =~ ~s(id="site-theme-dark")
    assert html =~ ~s(id="site-theme-light")

    # THE PAGE: the design's three sections, with the site's own host.
    assert html =~ "up and running"
    assert html =~ "HOW A PAGE IS SERVED"
    assert html =~ "Three steps to replace this page."
    assert html =~ "https://#{site.host}"

    assert html =~ ~s(href="/auth")
    assert html =~ ~s(href="https://mishka.tools/cms/docs")
    refute html =~ ~s(href="#")
  end

  test "draws the media library's logo three times, as the file or one of its variants, and the endpoint serves it",
       %{
         site: site,
         logo: logo
       } do
    {:ok, _view, html} = live(on_site(), "/")

    assert String.starts_with?(logo.relative_path, "/uploads/#{site.id}/media/")

    file = Path.basename(logo.relative_path)

    logos =
      for [img] <- Regex.scan(~r/<img [^>]*>/, html),
          [_, src] <- [Regex.run(~r/ src="([^"]+)"/, img)],
          String.contains?(src, file),
          do: src

    assert length(logos) == 3, "header, hero and footer"
    assert Enum.all?(logos, &String.starts_with?(&1, "/uploads/#{site.id}/"))

    conn = get(on_site(), logo.relative_path)

    assert response(conn, 200)
    assert [type] = get_resp_header(conn, "content-type")
    assert type =~ "image/png"
  end

  # FROM THE HEAD: the layout's `seo_tags` are drawn there by `page_head/1`, and the body carries no
  # stylesheet link of its own.
  test "links the fonts the design is set in from the head", %{} do
    {:ok, _view, html} = live(on_site(), "/")

    [head, body] = String.split(html, "</head>", parts: 2)

    assert head =~ ~s(rel="preconnect")
    assert head =~ ~s(href="https://fonts.gstatic.com")
    assert head =~ ~s(crossorigin="anonymous")

    assert head =~
             "https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600&amp;family=Geist+Mono:wght@400;500&amp;display=swap"

    refute body =~ "fonts.googleapis.com"
  end

  # A VISITOR IS READ ONLY WHERE THE LAYOUT NAMES ONE, and the layout hands the header
  # `@current_user`, so this page loads the signed-in visitor like any page that shows one.
  describe "the header's visitor" do
    test "offers Sign in to a visitor who is not signed in", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      assert html =~ ~r/<a href="\/auth"[^>]*>\s*Sign in\s*<\/a>/
      refute html =~ "site-user-menu"
      refute html =~ "site-sign-out"
    end

    # THE PAGE BEING VIEWED TRAVELS AS A SIGNED `return_to` (`ReturnTo.returning/2`), so a visitor
    # who signs in from the header lands back on the page they were reading.
    test "Sign in on another page brings the visitor back to it once signed in", %{
      site: site,
      layout: layout
    } do
      seed_auth_pages!(site)
      routed_page!(site, layout, "/buy/x")
      user = create_user!(site_id: site.id)

      {:ok, _view, html} = live(on_site(), "/buy/x")

      [href] =
        Regex.run(~r/<a href="([^"]*)"[^>]*>\s*Sign in\s*<\/a>/, html, capture: :all_but_first)

      sign_in = String.replace(href, "&amp;", "&")
      assert %URI{path: "/auth", query: query} = URI.parse(sign_in)
      assert %{"return_to" => token} = URI.decode_query(query)
      assert ReturnTo.verify(@endpoint, token) == "/buy/x"

      {:ok, view, _html} = live(on_site(), sign_in)

      {:error, {:redirect, %{to: handoff}}} =
        view
        |> form("#auth-sign-in-form", user: %{email: to_string(user.email), password: @password})
        |> render_submit()

      assert on_site() |> get(handoff) |> redirected_to() == "/buy/x"
    end

    test "shows a signed-in visitor their email in place of Sign in", %{site: site} do
      user = create_user!(site_id: site.id)

      {:ok, _view, html} = live(signed_in_as(user), "/")

      assert html =~ ~s(id="site-user-email")
      assert html =~ to_string(user.email)
      refute html =~ ~r/>\s*Sign in\s*</
      refute html =~ "site-admin-console"
    end

    test "the Sign out in the menu signs the visitor out", %{site: site} do
      user = create_user!(site_id: site.id)
      conn = signed_in_as(user)

      {:ok, _view, html} = live(conn, "/")
      [form] = Regex.run(~r/<form[^>]*id="site-sign-out-form"[^>]*>.*?<\/form>/s, html)

      # THE FORM THE BROWSER SUBMITS: the route, the method override and the token a form carries.
      assert form =~ ~s(action="/auth/sign-out")
      assert form =~ ~r/name="_method"[^>]*value="delete"/
      assert [_, token] = Regex.run(~r/name="_csrf_token"[^>]*value="([^"]+)"/, form)

      signed_out = delete(conn, "/auth/sign-out", %{"_csrf_token" => token})

      assert redirected_to(signed_out) == "/"
      assert Plug.Conn.get_session(signed_out, "live_socket_id") == nil

      # AND THE NEXT PAGE KNOWS: the same browser is offered Sign in again.
      {:ok, _view, after_html} =
        signed_out |> Phoenix.ConnTest.recycle() |> with_site_host() |> live("/")

      assert after_html =~ ~r/<a href="\/auth"[^>]*>\s*Sign in\s*<\/a>/
      refute after_html =~ to_string(user.email)
    end

    # THE ADMIN TOPBAR'S SIGN OUT carries no `return_to`, so a master goes home, and home says why
    # they are there: the flash survives the redirect into the page's first render and its live one.
    test "a master who signs out in the admin topbar lands home told they are signed out" do
      master = create_user!(site_id: nil)

      master
      |> Ash.Changeset.for_update(
        :assign_permissions,
        %{permission_ids: [permission!("admin:dashboard:*").id]},
        authorize?: false
      )
      |> Ash.update!()

      dashboard =
        on_site()
        |> Plug.Test.init_test_session(%{master_mode: true})
        |> AshAuthentication.Plug.Helpers.store_in_session(master)
        |> get("/admin/dashboard")

      [form] =
        Regex.run(
          ~r/<form[^>]*id="admin-sign-out-form"[^>]*>.*?<\/form>/s,
          html_response(dashboard, 200)
        )

      assert [_, token] = Regex.run(~r/name="_csrf_token"[^>]*value="([^"]+)"/, form)

      signed_out =
        dashboard
        |> Phoenix.ConnTest.recycle()
        |> with_site_host()
        |> delete("/auth/sign-out", %{"_csrf_token" => token})

      assert redirected_to(signed_out) == "/"

      {:ok, view, html} =
        signed_out |> Phoenix.ConnTest.recycle() |> with_site_host() |> live("/")

      assert html =~ "You are now signed out"
      assert render(view) =~ "You are now signed out"
      assert html =~ ~r/<a href="\/auth"[^>]*>\s*Sign in\s*<\/a>/
    end

    test "offers an admin the console and their account settings", %{site: site} do
      admin = create_user!(site_id: site.id)

      admin
      |> Ash.Changeset.for_update(
        :assign_permissions,
        %{permission_ids: [permission!("admin:dashboard:*").id]},
        authorize?: false,
        tenant: site.id
      )
      |> Ash.update!()

      {:ok, _view, html} = live(signed_in_as(admin), "/")

      assert [console] = Regex.run(~r/<a [^>]*id="site-admin-console"[^>]*>/, html)
      assert console =~ ~s(href="/admin/dashboard")
      assert html =~ ~s(href="/admin/dashboard/settings?tab=preferences")
    end
  end

  # A GROUP OF LINKS IS WRITTEN INTO THE LAYOUT, so it is the real compiler that has to take it: the
  # dropdown's `Phoenix.LiveView.JS` commands, its ids and the phone panel's list. The dev sites'
  # header is this, with their own links.
  describe "the header's group of links" do
    @group [
      %{label: "Dev", children: [{"About", "/about"}, {"Pricing", "/pricing"}]}
    ]

    @tag nav: @group
    test "is a dropdown on the bar and a labelled list in the phone panel, drawn by the layout",
         %{} do
      {:ok, _view, html} = live(on_site(), "/")

      refute html =~ "failed to render"
      [header, _rest] = String.split(html, "</header>", parts: 2)

      assert header =~ ~s(id="site-nav-dev-button")
      assert header =~ ~s(aria-haspopup="menu")
      assert header =~ ~r/<span>\s*Dev\s*<\/span>/
      assert header =~ ~r/id="site-nav-dev-menu"[^>]*class="[^"]*\bhidden\b/

      # THE LINKS ARE THE SITE'S OWN ADDRESSES, in the dropdown and in the phone panel's list.
      assert [_, menu] = Regex.run(~r/id="site-nav-dev-menu"(.*?)<\/div>/s, header)

      assert Regex.scan(~r/href="([^"]*)"/, menu, capture: :all_but_first) == [
               ["/about"],
               ["/pricing"]
             ]

      assert [_, panel] = Regex.run(~r/role="group"(.*?)<\/div>/s, header)
      assert panel =~ ~s(href="/about")
      assert panel =~ ~s(href="/pricing")
      assert header =~ ~s(aria-labelledby="site-nav-dev-label")

      # THE COMMANDS THE CLIENT READS, as the language switcher's are: a JSON list in the attribute.
      assert header =~
               ~r/phx-click-away="\[\[&quot;hide&quot;,\{&quot;to&quot;:&quot;#site-nav-dev-menu&quot;\}\]/

      assert header =~ "site-nav-dev-button"
    end

    test "is not there when the site passes none, which is every production install", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      refute html =~ "site-nav-"
      refute html =~ ~s(role="group")
    end
  end

  describe "the header's language switcher" do
    test "is not there while the site publishes in one language", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      refute html =~ "site-language-menu"
      refute html =~ "hreflang"
    end

    test "lists every language of a site that has two, flagged and named, the current one marked",
         %{site: site} do
      {:ok, _} = Settings.put("site.languages", ["en", "he"], site_id: site.id)

      {:ok, _view, html} = live(on_site(), "/")

      assert html =~ "site-language-menu"
      assert html =~ ~s(href="/he")
      assert html =~ Languages.flag("en")
      assert html =~ Languages.flag("he")
      assert html =~ Languages.name("en")
      assert html =~ Languages.name("he")

      assert [[english]] = Regex.scan(~r/<a [^>]*aria-current="true"[^>]*>/, html)
      assert english =~ ~s(hreflang="en")

      {:ok, _view, in_hebrew} = live(on_site(), "/he")

      assert [[hebrew]] = Regex.scan(~r/<a [^>]*aria-current="true"[^>]*>/, in_hebrew)
      assert hebrew =~ ~s(hreflang="he")
    end

    # A LANGUAGE CHANGE IS A LIVE NAVIGATION: the switcher's links are `navigate` links, so the click
    # is answered with a live redirect inside the open socket (a page load would be a plain
    # `redirect`), into the same `live_session`. The root layout drew `<html lang dir>` once, for the
    # page the HTTP response was for, so the layout of each page the socket lands on names its own
    # language and direction in an element whose `phx-mounted` sets them on the document.
    test "changes language in the open socket, and each page names its language and direction",
         %{site: site} do
      {:ok, _} = Settings.put("site.languages", ["en", "he"], site_id: site.id)

      {:ok, view, html} = live(on_site(), "/")

      assert html_tag(html) =~ ~s(lang="en")
      assert html_tag(html) =~ ~s(dir="ltr")
      assert lang_dir(view) == {"en", "ltr"}

      result = view |> element(~s(#site-language-menu a[hreflang="he"])) |> render_click()
      assert {:error, {:live_redirect, %{to: "/he", kind: :push}}} = result

      {:ok, hebrew, _html} = follow_redirect(result, on_site())

      assert lang_dir(hebrew) == {"he", "rtl"}
      assert has_element?(hebrew, "#site-lang-he")
      refute has_element?(hebrew, "#site-lang-en")

      # AND BACK, the same way, to the page that says English and left to right.
      result = hebrew |> element(~s(#site-language-menu a[hreflang="en"])) |> render_click()
      assert {:error, {:live_redirect, %{to: "/"}}} = result

      {:ok, english, _html} = follow_redirect(result, on_site())

      assert lang_dir(english) == {"en", "ltr"}
      assert has_element?(english, "#site-lang-en")
    end

    # THE FIRST LOAD STILL SAYS IT IN THE DOCUMENT, which is what a crawler and a browser without a
    # socket read; the element only repeats it.
    test ~s(a full load of a Hebrew page is `<html lang="he" dir="rtl">`), %{site: site} do
      {:ok, _} = Settings.put("site.languages", ["en", "he"], site_id: site.id)

      {:ok, view, html} = live(on_site(), "/he")

      assert html_tag(html) =~ ~s(lang="he")
      assert html_tag(html) =~ ~s(dir="rtl")
      assert lang_dir(view) == {"he", "rtl"}
    end

    test "is in the navbar and not the footer", %{site: site} do
      {:ok, _} = Settings.put("site.languages", ["en", "he"], site_id: site.id)

      {:ok, _view, html} = live(on_site(), "/")

      [header, rest] = String.split(html, "</header>", parts: 2)
      [_before_footer, footer] = String.split(rest, "<footer", parts: 2)

      assert header =~ "site-language-menu"
      refute footer =~ "hreflang"
      refute footer =~ "site-language"
    end
  end

  # ONE COLUMN FOR EVERY PAGE, the layout's: the home page draws its sections into it, and the
  # dotted welcome runs from one edge of the window to the other through the theme's utility.
  describe "the width" do
    test "the page is drawn in the layout's column, with no column of its own", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      assert [main] = Regex.run(~r/<main id="site-main"[^>]*>/, html)
      assert main =~ ~s(class="mx-auto w-full max-w-[1160px] flex-1 px-8 pb-24")

      [_before, page] = String.split(html, main, parts: 2)
      [page, _after] = String.split(page, "</main>", parts: 2)

      refute page =~ "max-w-[1160px]"
      assert page =~ ~r/<section class="site-bleed /
    end
  end

  # WHAT A PAGE HANDS THE LAYOUT, through `runtime:page:frame`: a plugin here stands in for an
  # extension, answering for the home page with what `:persistent_term` holds for the test.
  defmodule FrameProbe do
    @moduledoc false
    use MishkaInstaller.Event.Hook, event: "runtime:page:frame"

    @impl true
    def call(%{section: "starter", page: %{path: "/:lang"}} = frame) do
      case :persistent_term.get({__MODULE__, :answer}, nil) do
        nil -> {:reply, frame}
        answer -> {:reply, :halt, Map.merge(frame, answer.(frame))}
      end
    end

    def call(frame), do: {:reply, frame}
  end

  # An extension's interactive piece, as the docs' version picker is.
  defmodule Picker do
    @moduledoc false
    use Phoenix.Component

    attr :id, :string, required: true
    attr :current, :string, default: nil

    def version_select(assigns) do
      ~H"""
      <button id={@id} type="button" data-current={@current}>v{@current}</button>
      """
    end
  end

  defp answer!(answer) do
    :persistent_term.put({FrameProbe, :answer}, answer)

    {:ok, _} =
      MishkaInstaller.Event.Event.write(%{
        name: FrameProbe,
        event: "runtime:page:frame",
        extension: :mishka_installer,
        status: :started
      })

    :ok = MishkaInstaller.Event.EventHandler.do_compile("runtime:page:frame", :start, false)

    on_exit(fn ->
      :persistent_term.erase({FrameProbe, :answer})
      MishkaInstaller.Event.Event.unregister(:name, FrameProbe, false)
      MishkaInstaller.Event.EventHandler.do_compile("runtime:page:frame", :start, false)
    end)
  end

  describe "the section bar" do
    test "is not drawn for a page that hands the layout none", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      refute html =~ "site-section-bar"
    end

    test "is drawn under the header with the links and the component a page hands it", %{} do
      answer!(fn %{language: language} ->
        %{
          section_bar: %{
            title: "Blog",
            title_path: "/blog",
            links: [
              %{label: "Posts", path: "/blog", current: true},
              %{label: "Tags", path: "/blog/tags"}
            ],
            component: {Picker, :version_select},
            assigns: %{id: "probe-version", current: language}
          }
        }
      end)

      {:ok, view, html} = live(on_site(), "/")

      [_header, rest] = String.split(html, "</header>", parts: 2)
      [bar, _page] = String.split(rest, ~s(<main id="site-main"), parts: 2)

      assert bar =~ ~s(id="site-section-bar")
      assert bar =~ ~r/<a [^>]*href="\/blog\/tags"[^>]*>\s*Tags\s*<\/a>/
      assert bar =~ ~r/<a [^>]*aria-current="page"[^>]*>\s*Posts/
      assert has_element?(view, ~s(#site-section-bar #probe-version[data-current="en"]))
    end
  end

  describe "the languages a page hands the layout" do
    setup %{site: site} do
      {:ok, _} = Settings.put("site.languages", ["en", "ar", "he"], site_id: site.id)
      :ok
    end

    test "are the page's own editions when no extension answers for it", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      assert hreflangs(html) == ["en", "ar", "he"]
    end

    # AN ENGLISH RECORD WITH AN ARABIC TRANSLATION AND NO HEBREW ONE, each at its own address.
    test "are the record's own when an extension answers for it, a missing one left out", %{} do
      answer!(fn _frame ->
        %{
          translations: [
            %{language: "en", path: "/", title: "Home"},
            %{language: "ar", path: "/ar", title: "الرئيسية"}
          ]
        }
      end)

      {:ok, _view, html} = live(on_site(), "/")

      [header, _rest] = String.split(html, "</header>", parts: 2)

      assert hreflangs(header) == ["en", "ar"]
      assert [ar] = Regex.run(~r/<a [^>]*hreflang="ar"[^>]*>/, header)
      assert ar =~ ~s(href="/ar")
      assert ar =~ ~s(title="الرئيسية")
      refute header =~ ~s(hreflang="he")

      # THE HEAD SAYS THE SAME: an `hreflang` link per language the record is in.
      [head, _body] = String.split(html, "</head>", parts: 2)
      assert head =~ ~r/<link[^>]*hreflang="ar"/
      refute head =~ ~r/<link[^>]*hreflang="he"/
    end

    # A PATH ON THE SITE IS LIVE, AN ADDRESS ON THE WEB IS ANOTHER SITE: only a plain link gets a
    # visitor there.
    test "link a path on the site live, and an address on the web with a plain href", %{} do
      answer!(fn _frame ->
        %{
          translations: [
            %{language: "en", path: "/"},
            %{language: "he", path: "/he"},
            %{language: "ar", path: "https://ar.example.test/"}
          ]
        }
      end)

      {:ok, _view, html} = live(on_site(), "/")

      [header, _rest] = String.split(html, "</header>", parts: 2)

      assert [he] = Regex.run(~r/<a [^>]*hreflang="he"[^>]*>/, header)
      assert he =~ ~s(href="/he")
      assert he =~ ~s(data-phx-link="redirect")

      assert [ar] = Regex.run(~r/<a [^>]*hreflang="ar"[^>]*>/, header)
      assert ar =~ ~s(href="https://ar.example.test/")
      refute ar =~ "data-phx-link"
    end

    test "hide the switcher when the record is in one language", %{} do
      answer!(fn _frame -> %{translations: [%{language: "en", path: "/"}]} end)

      {:ok, _view, html} = live(on_site(), "/")

      refute html =~ "site-language-menu"
    end
  end

  # THE OPENING TAG OF THE DOCUMENT, which only a response's root layout draws.
  defp html_tag(html), do: hd(Regex.run(~r/<html[^>]*>/, html))

  # WHAT THE PAGE'S LAYOUT SETS ON THE DOCUMENT when it mounts: the `lang` and the `dir` its
  # `phx-mounted` element writes, read from the commands the client is handed.
  defp lang_dir(view) do
    [marker] = Regex.run(~r/<span [^>]*id="site-lang-[^"]*"[^>]*>/, render(view))
    [_, json] = Regex.run(~r/phx-mounted="([^"]*)"/, marker)

    set =
      json
      |> String.replace("&quot;", ~s("))
      |> Jason.decode!()
      |> Map.new(fn ["set_attr", %{"attr" => [name, value], "to" => "html"}] -> {name, value} end)

    {set["lang"], set["dir"]}
  end

  defp hreflangs(html) do
    ~r/<a [^>]*role="menuitem"[^>]*hreflang="([^"]+)"/
    |> Regex.scan(html, capture: :all_but_first)
    |> List.flatten()
  end

  describe "the version" do
    test "is the application's, read when the page is drawn", %{} do
      {:ok, _view, html} = live(on_site(), "/")

      version = to_string(Application.spec(:mishka_cms, :vsn))

      assert version =~ ~r/\A\d+\.\d+\.\d+/
      assert html =~ "<span>v#{version}</span>"
      refute html =~ "v1.0"
    end
  end

  defp signed_in_as(user) do
    on_site()
    |> Plug.Test.init_test_session(%{})
    |> AshAuthentication.Plug.Helpers.store_in_session(user)
  end

  defp permission!(name) do
    case Permission |> Ash.Query.filter(name == ^name) |> Ash.read_one(authorize?: false) do
      {:ok, nil} -> create_permission!(name: name)
      {:ok, permission} -> permission
    end
  end

  # A page of the site at `path` in the starter layout, in the routing table the way a boot puts it,
  # and gone from it when the test exits.
  defp routed_page!(site, layout, path) do
    page =
      create_page!(
        site_id: site.id,
        path: path,
        layout_id: layout.id,
        template: ~S(<div id="page-body">page</div>)
      )

    :ok =
      WebRunTimeMetaDataState.save(%{
        id: page.id,
        site: site.name,
        path: page.path,
        title: page.name,
        created_at: DateTime.utc_now(),
        section: "Page",
        priority: 0
      })

    on_exit(fn ->
      WebRunTimeMetaDataState.delete(page.id)
      module = Helpers.module_name(page.id, site.name, "Page")
      :code.purge(module)
      :code.delete(module)
    end)

    page
  end

  defp with_site_host(conn) do
    conn
    |> Map.put(:host, "localhost")
    |> Map.update!(:req_headers, &[{"host", "localhost"} | List.keydelete(&1, "host", 0)])
  end

  defp on_site do
    Phoenix.ConnTest.build_conn()
    |> Map.put(:host, "localhost")
    |> Map.update!(:req_headers, &[{"host", "localhost"} | List.keydelete(&1, "host", 0)])
  end
end
