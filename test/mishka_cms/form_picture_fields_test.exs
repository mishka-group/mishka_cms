# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.FormPictureFieldsTest do
  @moduledoc """
  Every picture a form of the core or an installed extension asks for is filled from the site's
  media library.

  A field whose name says it holds a picture — `featured_image_url`, `avatar_url`,
  `cover_image_url`, a logo, a banner… — carries `ui do extra %{media: :images} end`, which
  `MishkaCmsCoreWeb.UIAdapters.Admin` draws as the picture field: an upload, a pick from the library,
  or a typed address. So every form holding one is drawn by that adapter, or by one of an extension
  that hands its picture fields to it; on another the field is a plain address again.
  """
  use ExUnit.Case, async: true

  alias MishkaCms.Test.Packages
  alias MishkaGervaz.Resource.Info.Form, as: FormInfo

  @media_field MishkaCmsCoreWeb.Live.Admin.Components.MediaField
  @picture ~r/(^|_)(image|avatar|cover|logo|thumbnail|banner|photo|picture)(_url)?$/

  defp forms do
    for module <- Packages.modules(Packages.extensions()),
        Ash.Resource.Info.resource?(module),
        FormInfo.fields(module) != [],
        do: module
  end

  # A field whose `ui` is a function draws itself, so it names no media library.
  defp media(%{ui: ui}) when is_map(ui), do: get_in(ui, [:extra, :media])
  defp media(_field), do: nil

  test "every picture field is filled from the media library" do
    pictures =
      for resource <- forms(),
          field <- FormInfo.fields(resource),
          field.type == :text,
          Regex.match?(@picture, to_string(field.name)),
          do: {resource, field}

    assert pictures != []

    plain = for {resource, field} <- pictures, media(field) == nil, do: {resource, field.name}

    assert plain == [],
           "these picture fields are a plain address, not one from the media library: " <>
             inspect(plain)
  end

  test "every form with a picture field draws it with the media library" do
    adapters =
      for resource <- forms(),
          Enum.any?(FormInfo.fields(resource), &media/1),
          uniq: true,
          do: {resource, FormInfo.config(resource).presentation.ui_adapter}

    assert adapters != []

    plain =
      for {resource, adapter} <- adapters,
          not draws_media_field?(adapter),
          do: {resource, adapter}

    assert plain == [],
           "these forms draw their picture fields as plain addresses: " <> inspect(plain)
  end

  # What the form's adapter draws for a picture field, read off its render: the media library field
  # of `MishkaCmsCoreWeb.UIAdapters.Admin`, whether the adapter is that one or one of an extension that
  # hands its picture fields to it.
  defp draws_media_field?(adapter) do
    assigns = %{
      __changed__: nil,
      extra: %{media: :images},
      id: "picture",
      name: "picture",
      value: nil,
      state: nil,
      field: nil,
      myself: nil
    }

    %Phoenix.LiveView.Rendered{dynamic: dynamic} = adapter.text_input(assigns)

    Enum.any?(dynamic.(false), &match?(%Phoenix.LiveView.Component{component: @media_field}, &1))
  end
end
