# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.RequestLog do
  @moduledoc """
  Keeps the address of a private link out of the log.

  Phoenix writes the path of every request, `GET /en/auth/password-reset/<token>`, at `:info`, the level a server runs
  at. `:filter_parameters` hides a parameter by its name, and never touches the path. Whoever reads the log, or the
  service it is sent to, could open the link while it still works.

  The rule is a name: **the secret part of an address is captured as `:token`**, by a route of the router
  (`/webhooks/pay/:token`) or by the pattern of a page (`/:lang/auth/magic-link/:token`), wherever a site moved the
  page. A request of such an address has no line, at its start or at its end. An extension has nothing to register.

  `MishkaCmsWeb.Endpoint` gives it to `Plug.Telemetry` as `:log`. A proxy in front of the host writes a log of its own.
  """

  alias MishkaCmsCore.Runtime.Plugs.SiteLookupPlug
  alias MishkaCmsCore.Runtime.States.WebRunTimeMetaDataState

  @secret "token"
  @methods ~w(GET POST PUT PATCH DELETE)

  @doc """
  The level the lines of the request are written at, `false` for none, as `Plug.Telemetry` takes it in `:log`.

  THE ENDPOINT ANSWERS BEFORE THE PAGES ARE LOADED, and a table that is not there raises. Phoenix's logger is detached
  for good by one raise, so nobody would log a request again until the next start: until the pages are known no address
  can be told from a private one, and none is written.
  """
  @spec level(Plug.Conn.t(), module()) :: :info | false
  def level(%Plug.Conn{request_path: path, host: host}, router \\ MishkaCmsWeb.Router) do
    if secret_route?(router, path, host) or secret_page?(path, host), do: false, else: :info
  rescue
    ArgumentError -> false
  end

  # ASKED FOR EVERY METHOD, whichever the request has: a `HEAD`, or a `GET` of an address that takes only a `POST`,
  # carries the same secret.
  defp secret_route?(router, path, host) do
    Enum.any?(@methods, fn method ->
      case Phoenix.Router.route_info(router, method, path, host) do
        %{path_params: captured} -> is_map_key(captured, @secret)
        :error -> false
      end
    end)
  end

  defp secret_page?(path, host) do
    case SiteLookupPlug.site_for(host) do
      {:ok, %{name: site}} ->
        path
        |> WebRunTimeMetaDataState.resolve_all(site)
        |> Enum.any?(fn {_page, captured} -> is_map_key(captured, @secret) end)

      {:error, :not_found} ->
        false
    end
  end
end
