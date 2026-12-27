# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.BodyParsersTest do
  @moduledoc """
  An extension's own body parser, listed in `config :mishka_cms, body_parsers:`, reads the bodies of its
  addresses before the host's JSON parser, so the extension says what a body that cannot be read answers.
  Every other address keeps the host's.
  """
  use MishkaCmsWeb.ConnCase, async: true

  @broken ~s({"half": )

  test "a listed parser reads the bodies of its own addresses, a broken one too", %{conn: conn} do
    # No route: the parser is asked before the router.
    assert %{status: 404} = sent(conn, "/an-extension/words", @broken)
    assert_received {:an_extension_read, @broken}
  end

  test "a body of any other address is the host's to read", %{conn: conn} do
    assert_error_sent 400, fn -> sent(conn, "/another/words", @broken) end
    refute_received {:an_extension_read, _body}
  end

  defp sent(conn, path, body),
    do: conn |> put_req_header("content-type", "application/json") |> post(path, body)
end
