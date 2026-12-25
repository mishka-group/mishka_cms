# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.AgentFilesTest do
  @moduledoc """
  The files an agent reads stay true: every pointer leads to `AGENTS.md`, every link in the agent
  pages names a file that exists, and every row of `FRICTION.md` says what catches it now. The hard
  rules keep their number and name, every page is in an index, and every event the host fires is in
  its list.

  Links into `deps/` are left out: they exist only after `mix deps.get`, and `mix usage_rules.sync`
  writes them.
  """
  use ExUnit.Case, async: true

  @root Path.expand("../..", __DIR__)
  @caught_by ["check:", "skill rule", "helper:", "decided", "open"]
  @pointers ["CLAUDE.md", "GEMINI.md", ".cursorrules", ".github/copilot-instructions.md"]

  # The hard rules in their order. One taken out, renamed or renumbered fails here: this list is
  # changed only when the owner changes the rule.
  @rules [
    "Think before coding",
    "Simplicity first",
    "Reuse before you write",
    "Performance and safety first",
    "Local-only stays local",
    "Newest versions",
    "No private repository names",
    "Generate with Igniter",
    "Every macro is a Spark DSL, an Ash extension when it can be",
    "Ash for everything",
    "Plugin-based everywhere",
    "mishka_gervaz for every table and every form",
    "No secrets",
    "guarded_struct for every shape",
    "Read the newest docs first",
    "Apache-2.0 and REUSE",
    "Every word a person reads goes through gettext, the CMS's way",
    "The code style is the `mishka-code-design` skill, always",
    "Telemetry wherever it helps, the mishka_installer way",
    "The Ash ecosystem first, checked deeply in the newest docs",
    "Read the library's source before writing a helper for it",
    "One copy of each helper, in the closest folder of its callers",
    "Every site is isolated by `site_id`",
    "Event names follow one rule",
    "Use what the CMS has",
    "The same answer for everybody"
  ]

  test "every file an agent opens first sends it to AGENTS.md" do
    for pointer <- @pointers do
      assert read(pointer) =~ "AGENTS.md", "#{pointer} does not name AGENTS.md"
    end
  end

  test "every link in the agent pages names a file that exists" do
    broken =
      for page <- pages(),
          [_all, target] <- Regex.scan(~r/\]\(([^)#\s]+)(?:#[^)]*)?\)/, read(page)),
          not String.contains?(target, "://"),
          not String.starts_with?(target, "deps/"),
          path = Path.expand(target, Path.dirname(Path.join(@root, page))),
          not File.exists?(path),
          do: "#{page} → #{target}"

    assert broken == [], "links to missing files:\n" <> Enum.join(broken, "\n")
  end

  test "every FRICTION.md row says what catches it now" do
    rows =
      for line <- String.split(read("FRICTION.md"), "\n"),
          String.starts_with?(line, "| 20"),
          do: line |> String.trim("|") |> String.split("|") |> Enum.map(&String.trim/1)

    assert rows != [], "FRICTION.md has no dated rows"

    for [_date, _what, _where, caught] = row <- rows do
      assert String.starts_with?(caught, @caught_by),
             "#{inspect(row)} does not start its last column with one of #{inspect(@caught_by)}"
    end
  end

  test "AGENTS.md holds every hard rule, with its number and name" do
    [_before, rest] = String.split(read("AGENTS.md"), "\n## Hard rules\n")
    [rules | _after] = String.split(rest, "\n## ", parts: 2)

    held =
      for [_all, number, name] <- Regex.scan(~r/^(\d+)\. \*\*(.+?)\*\*/ms, rules),
          do: {String.to_integer(number), String.replace(name, ~r/\s+/, " ")}

    assert held == Enum.with_index(@rules, fn name, at -> {at + 1, name} end)
  end

  test "every page of docs is in an index, and every decision in its list" do
    indexes = ["docs/INDEX.md", "docs/adr/README.md", "docs/principles/README.md"]
    linked = Enum.flat_map(indexes, &linked/1)

    pages = pages() -- ["AGENTS.md", "FRICTION.md", "GLOSSARY.md", "docs/INDEX.md"]

    assert pages -- linked == []

    decisions = Enum.filter(pages(), &(&1 =~ ~r"^docs/adr/\d{4}-"))
    numbers = Enum.map(decisions, &String.slice(Path.basename(&1), 0, 4))

    assert decisions -- linked("docs/adr/README.md") == []
    assert numbers == Enum.uniq(numbers)
  end

  test "a page of principles is short enough to be read" do
    long =
      for page <- pages(),
          String.starts_with?(page, "docs/principles/"),
          length(String.split(read(page))) > 600,
          do: page

    assert long == []
  end

  test "every path an agent page names exists" do
    named = ~r/`((?:docs|lib|test|config|assets|\.claude|\.github)\/[\w.\/-]+)`/

    dead =
      for page <- pages(),
          not String.starts_with?(page, "docs/handoffs/2"),
          [_all, path] <- Regex.scan(named, read(page)),
          not File.exists?(Path.join(@root, path)),
          do: "#{page} → #{path}"

    assert dead == []
  end

  test "every event the host fires is in the list of events" do
    list = read("docs/agents/events-and-plugins.md")

    fired =
      for file <- Path.wildcard(Path.join(@root, "lib/**/*.{ex,heex}")),
          [_all, event] <-
            Regex.scan(
              ~r/"((?:RootHtml|RuntimeLive|ErrorHTML)\.[\w.]+|(?:runtime|web|api):\w+:\w+)"/,
              File.read!(file)
            ),
          uniq: true,
          do: event

    assert fired != []
    assert Enum.reject(fired, &String.contains?(list, "`#{&1}`")) == []
  end

  defp linked(index) do
    folder = Path.join(@root, Path.dirname(index))

    for [_all, target] <- Regex.scan(~r/\]\(([^)#\s]+)(?:#[^)]*)?\)/, read(index)),
        do: target |> Path.expand(folder) |> Path.relative_to(@root)
  end

  defp pages do
    docs =
      @root
      |> Path.join("docs/**/*.md")
      |> Path.wildcard()
      |> Enum.map(&Path.relative_to(&1, @root))

    ["AGENTS.md", "FRICTION.md", "GLOSSARY.md" | docs]
  end

  defp read(path), do: File.read!(Path.join(@root, path))
end
