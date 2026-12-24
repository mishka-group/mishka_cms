# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.JsonApiDomains do
  @moduledoc """
  Which of the installed domains answer on the JSON:API (`MishkaCmsWeb.AshJsonApiRouter`): the ones
  that declare one by using the `AshJsonApi.Domain` extension.
  """

  @doc "The domains of `domains` that declare a JSON:API, in their order."
  @spec declared([module()]) :: [module()]
  def declared(domains), do: Enum.filter(domains, &(AshJsonApi.Domain in Spark.extensions(&1)))
end
