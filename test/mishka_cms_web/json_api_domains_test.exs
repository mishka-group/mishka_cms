# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCmsWeb.JsonApiDomainsTest do
  @moduledoc """
  An extension's JSON:API is mounted because its domain is installed, with nothing named in the
  host: every installed domain that declares one is in the API and in its OpenAPI spec, and one that
  declares none is left out.
  """
  use ExUnit.Case, async: true

  alias MishkaCms.Test.AnExtension.{WithApi, WithoutApi}
  alias MishkaCmsWeb.{AshJsonApiRouter, JsonApiDomains}

  # The host's router with this extension installed.
  defmodule Router do
    @moduledoc false
    @domains JsonApiDomains.declared([WithoutApi, WithApi])

    use AshJsonApi.Router,
      domains: @domains,
      open_api: "/open_api",
      modify_open_api: {AshJsonApiRouter, :modify_open_api_spec, []}
  end

  test "only a domain that declares a JSON:API is in it" do
    assert JsonApiDomains.declared([WithoutApi, WithApi]) == [WithApi]
    assert Router.domains() == [WithApi]
  end

  test "an extension's route is in the spec, with the header every operation takes" do
    assert %{get: %{parameters: parameters}} =
             Map.new(Router.spec().paths)["/v1/tenant/admin/an-extension/thing"]

    assert "X-No-Tenant" in Enum.map(parameters, & &1.name)
  end

  test "the host mounts every installed domain that declares one" do
    installed = Application.fetch_env!(:mishka_cms, :ash_domains)
    mounted = AshJsonApiRouter.domains()

    assert mounted == JsonApiDomains.declared(installed)

    for domain <- [MishkaCmsCore.Runtime, MishkaCmsCore.Accounts, MishkaBlog, MishkaDocument] do
      assert domain in mounted
    end

    refute MishkaCmsCore.Mail in mounted
  end
end
