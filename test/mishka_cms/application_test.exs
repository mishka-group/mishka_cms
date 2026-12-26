# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.ApplicationTest do
  @moduledoc """
  The order the host starts its children in.

  The endpoint answers requests the moment it starts, so the caches that say whether a site is up or
  offline have to be loaded before it: started the other way round, an offline site is open to anyone
  for the first moments after a boot. Oban's jobs read those caches too, as the server starts and as
  it stops.

  The core's runtime processes come from `MishkaCmsCore.Supervision`, in its phases; what the core's
  and the builder's own applications start (`MishkaCmsCore.PubSub`, the editor's processes) is not
  started a second time here, which would stop the boot.
  """
  use ExUnit.Case, async: true

  alias MishkaCms.Test.Packages
  alias MishkaCmsCore.Runtime.States.{SettingsState, SiteState, TranslationsState}
  alias MishkaCmsCore.Supervision

  # `Supervisor.which_children/1` lists the newest child first, so a child started later sits earlier
  # in the list.
  defp started_after?(later, earlier) do
    ids = ids()
    Enum.find_index(ids, &(&1 == later)) < Enum.find_index(ids, &(&1 == earlier))
  end

  defp ids, do: MishkaCms.Supervisor |> Supervisor.which_children() |> Enum.map(&elem(&1, 0))

  defp id_of(child), do: Supervisor.child_spec(child, []).id

  test "the endpoint starts after the caches that say whether a site is up or offline" do
    for cache <- [SiteState, SettingsState, TranslationsState] do
      assert started_after?(MishkaCmsWeb.Endpoint, cache),
             "#{inspect(cache)} starts after the endpoint"
    end
  end

  test "the core's caches start before the endpoint and its engine after it" do
    for cache <- Supervision.children(:caches) do
      assert started_after?(MishkaCmsWeb.Endpoint, id_of(cache)),
             "#{inspect(id_of(cache))} starts after the endpoint"
    end

    for engine <- Supervision.children(:engine) do
      assert started_after?(id_of(engine), MishkaCmsWeb.Endpoint),
             "#{inspect(id_of(engine))} starts before the endpoint"
    end
  end

  # Started first is stopped last: a job reads settings, also one that ends as the server stops.
  test "Oban starts after the repo and the core's caches" do
    for child <- [MishkaCms.Repo | Enum.map(Supervision.children(:caches), &id_of/1)] do
      assert started_after?(Oban, child), "#{inspect(child)} starts after Oban"
    end
  end

  test "the PubSub and the extensions' processes are their own applications' children, not the host's" do
    ids = ids()
    extension_modules = MapSet.new(Packages.modules(Packages.extensions() -- [:mishka_cms_core]))

    for child <- [Phoenix.PubSub, MishkaCmsCore.PubSub] do
      refute child in ids, "the host starts #{inspect(child)} itself"
    end

    started_here = Enum.filter(ids, &MapSet.member?(extension_modules, &1))

    assert started_here == [],
           "the host starts an extension's own processes: #{inspect(started_here)}"

    assert is_pid(Process.whereis(MishkaCmsCore.PubSub))
  end
end
