# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.PermissionNamesTest do
  @moduledoc """
  Every permission-looking string literal in `lib/` and in the `lib/` of the core and every
  installed extension (`MishkaCms.Test.Packages.extensions/0`) follows the grammar: `*`, `admin:*`, or
  `admin:<dashboard|api>:<area>[:<sub>]` in lower snake_case, with `*` only as the whole last
  segment. `admin:dashboard` and `admin:api` are the prefixes `{:under, prefix}` takes; any
  prefix written in a `{:under, prefix}` (an extension's own area, `admin:dashboard:automation`) is
  a prefix too, not a name asked for.

  A literal is permission-looking when it is colon-separated words with no space and starts with
  `admin:` or ends in `:*`, or is `page:code:write`. Each word of a `~w` sigil is a literal, each
  piece of an interpolated string is one, and so is each quoted value of a template. The product
  page `/mish-cms` is left out: its demo lists names as copy, and its content stays as written.

  Every name the code asks for is one the install creates, and a list asks only for the leaf names
  it means: a held wildcard already covers every name below it.
  """
  use ExUnit.Case, async: true

  alias MishkaCms.Test.Packages
  alias MishkaCmsCore.Accounts.Checks.AccessPermissions

  @packages [:mishka_cms | Packages.extensions()]
  @copy ~w(lib/mishka_cms_web/live/mishka_cms_live.ex lib/mishka_cms_web/live/mishka_cms_live.html.heex)

  # The builder's graph demo runs only when `MISHKA_BUILDER_GRAPH_DEMO` is `"true"`, so no install
  # creates its name; only a master holding `*` opens it.
  @opt_in_demos ~w(mishka_cms_builder/lib/mishka_cms_builder/dev/graph_demo.ex)

  # A name the core builds from two pieces: the API name of the runtime type a generic action asks
  # for (`"admin:api:runtime:" <> type`). Every name it can make is one the install creates.
  # TODO: mishka-group/mishka_cms_core#224 names each one as a literal.
  @assembled [
    {"mishka_cms_core/lib/mishka_cms_core/runtime/resources/__checks/writes_source.ex",
     "admin:api:runtime:"}
  ]

  @looking ~r/^(admin:[a-z0-9_:*]*|[a-z0-9_:]+:\*|page:code:write)$/
  @grammar ~r/^(\*|admin:\*|admin:(dashboard|api)(:[a-z][a-z0-9_]*)*(:\*)?)$/
  @prefixes ~w(admin:dashboard admin:api)

  test "every permission name in the code follows the grammar" do
    wrong =
      for {file, path} <- sources(),
          file not in @copy,
          name <- names(Path.extname(file), File.read!(path)),
          not Regex.match?(@grammar, name),
          {file, name} not in @assembled,
          uniq: true,
          do: "#{file}: #{inspect(name)}"

    assert wrong == [], "not a permission name:\n" <> Enum.join(wrong, "\n")
  end

  # A NAME THE CODE ASKS FOR IS ONE A SITE CAN GRANT: the core install creates the core's names and
  # installing an extension creates its own, so a name on neither list is held by nobody but `*` and
  # the wildcards above it. `admin:dashboard` and `admin:api` are the prefixes `{:under, prefix}`
  # takes, not names.
  test "every permission name the code asks for is created by the install or an extension's" do
    listed =
      Enum.map(
        MishkaCmsCore.Install.Bootstrap.permissions() ++
          Enum.flat_map(provisions(), & &1.manifest().permissions),
        &elem(&1, 0)
      )

    missing =
      for {file, path} <- sources(),
          file not in @copy,
          name <- names(Path.extname(file), File.read!(path)),
          Regex.match?(@grammar, name),
          file not in @opt_in_demos,
          name not in listed,
          name not in @prefixes,
          uniq: true,
          do: "#{file}: #{inspect(name)}"

    assert missing == [], "not created by the install:\n" <> Enum.join(missing, "\n")
  end

  # A HELD WILDCARD COVERS EVERY NAME BELOW IT (`AccessPermissions.covers?/2`), so a wildcard listed
  # beside a name it covers asks for nothing more.
  test "no list asks for a wildcard beside a name it covers" do
    redundant =
      for {file, path} <- sources(),
          file not in @copy,
          Path.extname(file) != ".heex",
          {wide, narrow} <- redundant(File.read!(path)),
          uniq: true,
          do: "#{file}: #{inspect(wide)} beside #{inspect(narrow)}"

    assert redundant == [], "a wildcard beside a name it covers:\n" <> Enum.join(redundant, "\n")
  end

  test "the scan finds typos, old names and names assembled from pieces" do
    source = ~S'''
    x = ["admin:dashbord:page", "admin:site:*", "media:*", "blog:post:*", "page:code:write"]
    y = ~w(admin:blog:* admin:api:runtime:page)
    z = "admin:dashboard:#{area}" <> ~H(<.x permission={"admin:users:*"} />)
    ok = ["admin:dashboard:runtime:page", "admin:api:*", "admin:*", "*", "blog:post:published", "a b:*"]
    '''

    assert ".ex" |> names(source) |> Enum.reject(&Regex.match?(@grammar, &1)) |> Enum.sort() ==
             Enum.sort([
               "admin:dashbord:page",
               "admin:site:*",
               "media:*",
               "blog:post:*",
               "page:code:write",
               "admin:blog:*",
               "admin:dashboard:",
               "admin:users:*"
             ])

    assert names(".heex", ~s(<.x permission={"admin:dashbord:page"} class="a b" />)) ==
             ["admin:dashbord:page"]
  end

  test "the scan finds a wildcard beside a name it covers, within one list" do
    source = ~S'''
    x = [permissions: ["admin:dashboard:runtime:*", "admin:dashboard:runtime:page", "not a name"]]
    y = ~w(admin:api:* admin:api:code)
    ok = [["admin:dashboard:*"], ["admin:dashboard:runtime:page", "admin:api:runtime:page"]]
    '''

    assert source |> redundant() |> Enum.sort() == [
             {"admin:api:*", "admin:api:code"},
             {"admin:dashboard:runtime:*", "admin:dashboard:runtime:page"}
           ]
  end

  # Every extension that gives a site its permission names ships a `<Extension>.Provision` whose
  # `manifest/0` lists them (`MishkaCmsCore.Runtime.ExtensionProvision`).
  defp provisions do
    for module <- Packages.modules(Packages.extensions()),
        String.ends_with?(inspect(module), ".Provision"),
        function_exported?(module, :manifest, 0),
        do: module
  end

  # Every file in the project and in every installed extension, as `{label, path}`; see
  # `MishkaCms.Test.Packages.sources/2`.
  defp sources do
    for package <- @packages,
        source <- Packages.sources(package, "lib/**/*.{ex,exs,heex}"),
        do: source
  end

  defp names(extname, source), do: extname |> literals(source) |> Enum.filter(&looking?/1)

  defp looking?(text), do: Regex.match?(@looking, text)

  defp redundant(source) do
    for list <- lists(source),
        wide <- list,
        narrow <- list,
        wide != narrow and AccessPermissions.covers?(wide, narrow),
        do: {wide, narrow}
  end

  defp lists(source) do
    {_ast, found} =
      source
      |> Code.string_to_quoted!()
      |> Macro.prewalk([], fn
        {:sigil_w, _meta, [{:<<>>, _, [words]}, _mods]} = node, found when is_binary(words) ->
          {node, [Enum.filter(String.split(words), &looking?/1) | found]}

        list, found when is_list(list) ->
          {list, [Enum.filter(list, &(is_binary(&1) and looking?(&1))) | found]}

        node, found ->
          {node, found}
      end)

    found
  end

  defp literals(".heex", source),
    do: ~r/"([^"\s]*)"/ |> Regex.scan(source, capture: :all_but_first) |> List.flatten()

  defp literals(_elixir, source) do
    {_ast, found} =
      source
      |> Code.string_to_quoted!()
      |> Macro.prewalk([], fn
        {:sigil_w, _meta, [{:<<>>, _, [words]}, _mods]}, found when is_binary(words) ->
          {nil, String.split(words) ++ found}

        {:sigil_H, _meta, [{:<<>>, _, [template]}, _mods]}, found when is_binary(template) ->
          {nil, literals(".heex", template) ++ found}

        {:under, prefix}, found when is_binary(prefix) ->
          {nil, found}

        text, found when is_binary(text) ->
          {text, [text | found]}

        node, found ->
          {node, found}
      end)

    found
  end
end
