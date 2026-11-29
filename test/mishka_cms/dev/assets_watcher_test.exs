# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.Dev.AssetsWatcherTest do
  @moduledoc """
  The dev assets watcher reloads the open tabs only when a recompile changed an asset they are
  drawn with: `MishkaCms.Dev.AssetsWatcher.asset_hashes/1` read before and after it, compared by
  `reload?/2`. An edit that changes no stylesheet or script leaves every tab as it was, so a flash
  shown once is not lost to a reload.

  `async: false` — `AssetsState` is one ETS table for the whole node.
  """
  use ExUnit.Case, async: false

  alias MishkaCms.Dev.AssetsWatcher
  alias MishkaCmsCore.Runtime.States.AssetsState

  setup do
    site = "watcher-#{System.unique_integer([:positive])}"

    on_exit(fn ->
      AssetsState.delete(site, "css")
      AssetsState.delete(site, "js")
    end)

    %{site: site}
  end

  defp build(site, type, value) do
    hash = Base.encode16(:crypto.hash(:md5, value), case: :lower)

    :ok =
      AssetsState.save_batch([
        %{id: site, type: type, value: value, hash: hash, updated_at: DateTime.utc_now()}
      ])
  end

  test "a recompile that builds the same CSS and JS reloads nothing", %{site: site} do
    build(site, "css", ".a{color:red}")
    build(site, "js", "console.log(1)")
    before = AssetsWatcher.asset_hashes([site])

    build(site, "css", ".a{color:red}")
    build(site, "js", "console.log(1)")

    refute AssetsWatcher.reload?(before, AssetsWatcher.asset_hashes([site]))
  end

  test "a site's CSS that changed reloads the tabs", %{site: site} do
    build(site, "css", ".a{color:red}")
    before = AssetsWatcher.asset_hashes([site])

    build(site, "css", ".a{color:blue}")

    assert AssetsWatcher.reload?(before, AssetsWatcher.asset_hashes([site]))
  end

  test "a site's JS that changed reloads the tabs", %{site: site} do
    build(site, "js", "console.log(1)")
    before = AssetsWatcher.asset_hashes([site])

    build(site, "js", "console.log(2)")

    assert AssetsWatcher.reload?(before, AssetsWatcher.asset_hashes([site]))
  end

  test "an asset built for the first time reloads the tabs", %{site: site} do
    before = AssetsWatcher.asset_hashes([site])
    assert before[{site, "css"}] == nil

    build(site, "css", ".a{color:red}")

    assert AssetsWatcher.reload?(before, AssetsWatcher.asset_hashes([site]))
  end

  test "names the shared-base CSS and each site's CSS and JS", %{site: site} do
    assert AssetsWatcher.asset_hashes([site]) |> Map.keys() |> Enum.sort() ==
             Enum.sort([{"__shared_base__", "css"}, {site, "css"}, {site, "js"}])
  end
end
