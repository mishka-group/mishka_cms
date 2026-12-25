# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.SessionCookieTest do
  @moduledoc """
  The session's cookie has the name `config :mishka_cms, session_cookie:` gives it, `_mishka_cms_key` when it
  gives none, and is the only cookie an answer sets: two sites on one host clash over this one alone.

  `async: false`: the install flag and `SiteState` are the node's.
  """
  use MishkaCmsWeb.ConnCase, async: false

  import MishkaCms.Test.Factory

  alias MishkaCmsCore.Runtime.States.SiteState

  @name Application.compile_env(:mishka_cms, :session_cookie, "_mishka_cms_key")

  setup do
    site = create_site!(name: "localhost", host: "localhost", active: true, master: true)
    SiteState.save(Map.take(site, [:id, :name, :host, :priority, :active, :master]))
    seed_auth_pages!(site)
    :persistent_term.put(:mishka_installed, true)

    on_exit(fn ->
      SiteState.delete(site.id)
      :persistent_term.erase(:mishka_installed)
    end)
  end

  test "an answer sets the session under the configured name, and no other cookie", %{conn: conn} do
    conn =
      conn
      |> Map.put(:host, "localhost")
      |> Map.update!(:req_headers, &[{"host", "localhost"} | List.keydelete(&1, "host", 0)])
      |> get("/auth")

    assert Map.keys(conn.resp_cookies) == [@name]
  end
end
