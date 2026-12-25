# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.AgentActionsTest do
  @moduledoc """
  An agent reaches every section of the installed CMS: each Ash domain this project loads has a
  plugin on `"agent:actions"`, its application starts it, it runs here, and it declares or skips
  with a reason every action of the domain. The declarations are read off the loaded applications
  and set beside `:ash_domains`, so a package added later is checked without being listed here, and
  one that declares nothing, or whose plugin is stopped, is named.

  The sign-in providers hold no Ash resource. Their keys are site settings, so the settings' own
  actions reach them: an agent may set a client ID, a secret is a person's to set and is never read
  back.
  """
  # The settings' definitions and the running plugins are the node's.
  use MishkaCms.DataCase, async: false

  import MishkaCmsCore.Test.Factory, only: [create_user_with_permissions!: 2]

  alias MishkaCmsCore.Agent.{Actions, Prechecks}
  alias MishkaCmsCore.Runtime
  alias MishkaCmsCore.Runtime.SiteSetting
  alias MishkaCmsCore.Settings
  alias MishkaCmsCore.Test.AgentActionsCase

  @providers ~w(google github slack discord)

  test "every domain has a plugin that declares or skips each of its actions" do
    plugins = plugins()
    covered = Enum.flat_map(plugins, & &1.declaration().domains)

    assert domains() -- covered == [],
           "no agent reaches these domains; their extension needs a plugin on #{Actions.event()}"

    for plugin <- plugins do
      AgentActionsCase.covered!(plugin)
      AgentActionsCase.real!(plugin)
    end
  end

  test "each plugin runs here, and no two serve one name" do
    names = MapSet.new(Actions.all(), & &1.name)
    declared = Map.new(plugins(), &{&1, Enum.map(Actions.actions(&1), fn map -> map.name end)})

    stopped =
      for {plugin, own} <- declared, not MapSet.subset?(MapSet.new(own), names), do: plugin

    assert stopped == [], "these plugins serve no action here; are they started?"

    all = declared |> Map.values() |> List.flatten()
    assert all -- Enum.uniq(all) == []
  end

  describe "a sign-in provider's settings" do
    setup do
      Settings.load_definitions()
      site = create_site!()

      %{site: site, admin: create_user_with_permissions!(["*"], site_id: site.id)}
    end

    test "an agent sets each client ID, and the secret is a person's", %{site: site, admin: admin} do
      for provider <- @providers do
        id = "auth.providers.#{provider}.client_id"
        secret = "auth.providers.#{provider}.client_secret"

        assert {:ok, %{saved: [^id]}} = put(%{id => "id-of-#{provider}"}, site, admin)
        assert Settings.get_own(id, nil, site.id) == "id-of-#{provider}"

        assert {:refused, sentence} =
                 Prechecks.check(%{
                   resource: SiteSetting,
                   action: :put,
                   input: %{"values" => %{secret => "kept"}}
                 })

        assert sentence =~ secret
      end
    end

    test "a stored secret is never read back", %{site: site, admin: admin} do
      stored = Map.new(@providers, &{"auth.providers.#{&1}.client_secret", "sealed-#{&1}"})
      for {key, value} <- stored, do: {:ok, _} = Settings.put(key, value, site_id: site.id)

      assert {:ok, answered} =
               SiteSetting
               |> Ash.ActionInput.for_action(:read, %{}, actor: admin, tenant: site.id)
               |> Ash.run_action()

      shown =
        for %{key: key} = setting <- answered.settings,
            stored[key],
            into: %{},
            do: {key, {setting.value, setting.stored}}

      assert shown == Map.new(stored, fn {key, _value} -> {key, {nil, :set}} end)
      refute inspect(answered) =~ "sealed-"
    end
  end

  defp put(values, site, admin),
    do: Runtime.put_site_settings(values, actor: admin, tenant: site.id)

  # Every Ash domain a loaded application configures, the host's own list among them.
  defp domains do
    for({app, _, _} <- Application.loaded_applications(), do: app)
    |> Enum.flat_map(&Application.get_env(&1, :ash_domains, []))
    |> Enum.uniq()
    |> Enum.filter(&(Ash.Domain.Info.resources(&1) != []))
  end

  # The plugins on the event an installed application ships, started by it or not.
  defp plugins do
    for {app, _, _} <- Application.loaded_applications(),
        :mishka_installer in Application.spec(app, :applications),
        module <- Application.spec(app, :modules),
        Code.ensure_loaded?(module),
        function_exported?(module, :declaration, 0),
        match?(%Actions{}, module.declaration()),
        do: module
  end
end
