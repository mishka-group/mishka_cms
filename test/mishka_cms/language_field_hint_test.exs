# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.LanguageFieldHintTest do
  @moduledoc """
  Every form that asks an author for a language says where the language has to be declared.

  A row's `language` and the site's `site.languages` are two different settings, and only the second
  one decides whether a URL answers: `MishkaCmsCore.Runtime.Languages.admits?/3` holds a path's
  `:lang` capture to that list. So a post written in Arabic on a site publishing English and Hebrew
  is a correct, published row that no reader can reach — `/ar/blog/<slug>` is a 404, and nothing in
  the form said so. The chip row on the post now draws such an edition as a word rather than a dead
  link, which is honest but silent about the fix.

  The forms are found, not listed: every resource of every installed Mishka package whose form has a
  `:language` field, so a site checks the extensions it installed and no others. A field that picks
  from a fixed list written in the form (`:select`, `:segmented` or `:choice_cards` with its own
  options, a list or a function that builds one), such as the language a mail is sent in or the
  language a workflow script is written in, is not a site language and needs no hint; every
  other language field reads the site's languages and must point at the setting.

  This lives here rather than in each extension because the rule is one rule across all of them, and
  only this project has every installed extension compiled at once.
  """

  use ExUnit.Case, async: true

  alias MishkaGervaz.Resource.Info.Form, as: FormInfo

  # The core is installed on every site, so the search must find its two language forms; finding
  # none would mean the search itself broke.
  @core [MishkaCmsCore.Runtime.Page, MishkaCmsCore.Runtime.Translation]

  @fixed_choice [:select, :segmented, :choice_cards]

  test "the search finds the core's language forms" do
    found = Enum.map(language_fields(), fn {resource, _field} -> resource end)

    assert @core -- found == []
  end

  test "a site language field points the author at the site setting that makes it reachable" do
    for {resource, field} <- language_fields(), not fixed_choice?(field) do
      help = resolved(field)

      assert help =~ "Settings",
             "#{inspect(resource)}'s language field says nothing about the site setting: " <>
               inspect(help)

      assert help =~ "404",
             "#{inspect(resource)}'s language field does not say what happens without it: " <>
               inspect(help)
    end
  end

  defp language_fields do
    for {app, _desc, _vsn} <- Application.loaded_applications(),
        String.starts_with?(to_string(app), "mishka_"),
        {:ok, modules} = :application.get_key(app, :modules),
        module <- modules,
        Code.ensure_loaded?(module),
        function_exported?(module, :spark_dsl_config, 0),
        field = safe_field(module),
        field != nil,
        do: {module, field}
  end

  defp fixed_choice?(%{type: type, options: [_ | _]}), do: type in @fixed_choice

  defp fixed_choice?(%{type: type, options: options}) when is_function(options),
    do: type in @fixed_choice

  defp fixed_choice?(_field), do: false

  defp safe_field(module) do
    FormInfo.field(module, :language)
  rescue
    _not_a_form_resource -> nil
  end

  # `label`, `placeholder` and `description` all take a string or a zero-arity function, so that a
  # translated form does not leave its help text in English.
  defp resolved(field) do
    case field.ui && field.ui.description do
      text when is_binary(text) -> text
      fun when is_function(fun, 0) -> fun.()
      nil -> ""
    end
  end
end
