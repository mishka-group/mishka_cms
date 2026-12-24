# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

# Outside the case: `Phoenix.ConnTest` brings a `post` of its own.
defmodule MishkaCmsWeb.RequestLogTest.Nobody do
  def init(opts), do: opts
  def call(conn, _opts), do: conn
end

defmodule MishkaCmsWeb.RequestLogTest.Router do
  use Phoenix.Router, helpers: false

  alias MishkaCmsWeb.RequestLogTest.Nobody

  post "/webhooks/pay/:token", Nobody, :receive
  get "/orders/:id", Nobody, :show
  get "/*path", Nobody, :page
end

defmodule MishkaCmsWeb.RequestLogTest do
  @moduledoc """
  A link that is a secret is in no line of the log: a route or a page whose address captures `:token`.

  `async: false`: the level of the logger, the install flag and the table of the pages are process-global.
  """
  use MishkaCmsWeb.ConnCase, async: false

  import ExUnit.CaptureLog, only: [capture_log: 1]
  import MishkaCms.Test.Factory

  alias MishkaCmsCore.Install
  alias MishkaCmsCore.Runtime.States.{SiteState, WebRunTimeMetaDataState}
  alias MishkaCmsWeb.RequestLog
  alias MishkaCmsWeb.RequestLogTest.Router

  setup %{conn: conn} do
    Install.mark_installed!()
    host = "log-#{System.unique_integer([:positive])}.test"
    site = create_site!(name: host, host: host, active: true)

    :ok =
      SiteState.save(%{
        id: site.id,
        name: site.name,
        host: site.host,
        priority: site.priority,
        active: true
      })

    for path <- ["/:lang/auth/magic-link/:token", "/:lang/posts/:slug", "/about"] do
      :ok =
        WebRunTimeMetaDataState.save(%{
          id: Ecto.UUID.generate(),
          site: site.name,
          path: path,
          title: path,
          created_at: DateTime.utc_now(),
          section: "Page",
          priority: 0
        })
    end

    before = Logger.level()
    Logger.configure(level: :info)

    on_exit(fn ->
      Logger.configure(level: before)
      WebRunTimeMetaDataState.delete_by_site(site.name)
      SiteState.delete(site.id)
      :persistent_term.erase(:mishka_installed)
    end)

    {:ok, conn: %{conn | host: host}}
  end

  defp level(conn, method, path),
    do: RequestLog.level(%{conn | method: method, request_path: path}, Router)

  test "a page behind a token is not logged, in any language and for a HEAD too", %{conn: conn} do
    for path <- ["/en/auth/magic-link/s3cret", "/auth/magic-link/s3cret"],
        method <- ["GET", "HEAD"],
        do: assert(level(conn, method, path) == false)
  end

  test "a route behind a token is not logged, whatever the method", %{conn: conn} do
    for method <- ["POST", "GET", "HEAD", "OPTIONS"],
        do: assert(level(conn, method, "/webhooks/pay/s3cret") == false)
  end

  test "every other address is logged as before, a broken one too", %{conn: conn} do
    for path <- ["/", "/about", "/en/posts/tokens", "/orders/7", "/nothing/here", "/%zz", "/%ff"],
        do: assert(level(conn, "GET", path) == :info)

    assert level(%{conn | host: "nobody.test"}, "GET", "/about") == :info
  end

  test "the endpoint writes a line for a page, and none that holds the secret of another", %{
    conn: conn
  } do
    log = fn path -> capture_log(fn -> asked(conn, path) end) end

    assert log.("/about") =~ "GET /about"
    refute log.("/en/auth/magic-link/s3cret") =~ "s3cret"
  end

  # Neither page has a row to compile, so what the visitor gets is not asked.
  defp asked(conn, path) do
    get(conn, path)
  rescue
    _no_page -> :ok
  end
end
