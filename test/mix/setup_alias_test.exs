# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.SetupAliasTest do
  @moduledoc """
  A fresh clone follows `mix setup` and the README's "Get started" word for word, so neither may
  leave out a step or name a file that is not there.
  """
  use ExUnit.Case, async: true

  @order ["assets.setup", "copy_js_assets", "assets.build"]

  defp setup_steps, do: Mix.Project.config()[:aliases][:setup]

  # `mix admin_css` takes the icons from what `copy_js_assets` stages, and a site's script is bundled
  # from there.
  test "mix setup and the README stage the JavaScript before they build the assets" do
    commands = ~r/^mix .*$/m |> Regex.scan(File.read!("README.md")) |> Enum.join("\n")
    named = Regex.scan(~r/assets\.setup|copy_js_assets|assets\.build/, commands)

    assert @order == Enum.filter(setup_steps(), &(&1 in @order))
    assert @order == List.flatten(named)
  end

  test "every seed script that mix setup runs, or its head names, is there" do
    for "run " <> script <- setup_steps() do
      named = Regex.scan(~r"priv/repo/\w+\.exs", File.read!(script))

      assert named != []
      for [other] <- named, do: assert(File.exists?(other), "#{other} does not exist")
    end
  end
end
