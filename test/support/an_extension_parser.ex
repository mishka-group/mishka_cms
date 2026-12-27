# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.Test.AnExtensionParser do
  @moduledoc """
  The body parser of an extension the host has never heard of, listed in `config/test.exs`. It takes a JSON
  body sent to `/an-extension/<name>`, JSON or not, and hands what it read to the process of the request.
  """
  @behaviour Plug.Parsers

  @impl true
  def init(opts), do: opts

  @impl true
  def parse(%{path_info: ["an-extension", _name]} = conn, "application", "json", _params, opts) do
    {module, function, args} = opts[:body_reader]
    {:ok, body, conn} = apply(module, function, [conn, [length: 1_000] ++ args])

    send(self(), {:an_extension_read, body})
    {:ok, %{}, conn}
  end

  def parse(conn, _type, _subtype, _params, _opts), do: {:next, conn}
end
