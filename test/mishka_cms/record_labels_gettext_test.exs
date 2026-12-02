# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.RecordLabelsGettextTest do
  @moduledoc """
  Every record a refusal names by its `:label` — "That layout is not one this site can use." — can
  be translated.

  `SameSiteReference`, `SameWorkspaceVersion` and the blog's `RestoreVersion` put their `:label` into
  a sentence through the `errors` Gettext domain of `MishkaCmsCore.Gettext`, which reads the site's
  catalog. Each extension marks its labels with `dgettext_noop("errors", ...)`, and
  `mix mishka_cms_core.gettext.collect` writes them into this site's `priv/gettext/errors.pot`. This
  finds every label the host's resources declare, in every extension, so one added later and not
  marked, or not collected, fails here.

  This lives here rather than in each extension because only this project has every extension
  compiled at once.
  """
  use ExUnit.Case, async: true

  alias MishkaCmsCore.Runtime.Resources.Validations.SameSiteReference

  @labelled [
    SameSiteReference,
    MishkaDocument.Resources.Validations.SameWorkspaceVersion,
    MishkaBlog.Resources.Changes.RestoreVersion
  ]

  test "every label a refusal names is a msgid of the site's errors domain" do
    pot = Application.app_dir(:mishka_cms, "priv/gettext/errors.pot")

    msgids =
      pot
      |> Expo.PO.parse_file!()
      |> Map.fetch!(:messages)
      |> MapSet.new(&IO.iodata_to_binary(&1.msgid))

    labels = declared_labels()

    assert "layout" in labels
    assert "section" in labels
    assert "blogger profile" in labels

    missing = Enum.reject(labels, &MapSet.member?(msgids, &1))

    assert missing == [],
           "labels missing from #{Path.relative_to_cwd(pot)}: #{inspect(missing)}"
  end

  defp declared_labels do
    MishkaCmsCore.Activity.Discovery.resources()
    |> Enum.flat_map(&declared/1)
    |> Enum.flat_map(fn
      {module, opts} when module in @labelled -> List.wrap(opts[:label])
      _other -> []
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp declared(resource) do
    entities =
      Ash.Resource.Info.validations(resource) ++
        Ash.Resource.Info.changes(resource) ++
        Enum.flat_map(Ash.Resource.Info.actions(resource), &Map.get(&1, :changes, []))

    for entity <- entities, pair <- module_opts(entity), do: pair
  end

  defp module_opts(%Ash.Resource.Validation{validation: {module, opts}}), do: [{module, opts}]
  defp module_opts(%Ash.Resource.Change{change: {module, opts}}), do: [{module, opts}]
  defp module_opts(_entity), do: []
end
