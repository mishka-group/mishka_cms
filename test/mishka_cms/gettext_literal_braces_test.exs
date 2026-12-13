# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.GettextLiteralBracesTest do
  @moduledoc """
  Every word of the site's catalogue that holds a brace outside a placeholder reads as it is
  written, in every language.

  The site's backend reads its messages as MessageFormat 2 (`MishkaCmsCore.Gettext.Interpolation`),
  where `{` opens a placeholder: a literal brace is written `\\{`, and a message that starts with `.`
  is a quoted pattern, `{{.interface}}`. A brace left bare does not parse: the message is shown
  unchanged, its escapes too, with a warning in the log. The words come from every package
  `mix mishka_cms_core.gettext.collect` gathers here (the core, the builder, Blog, Document,
  MishkaGervaz), so this is the one place they are all formatted by the site's own backend.

  A word with a brace added later and not listed here fails, so it is read before it ships.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureLog

  alias MishkaCmsCore.Localized
  alias MishkaCmsCore.Runtime.Languages

  @as_written %{
    {"default",
     "A short line about the site. SEO tags read it as \\{\\{site.tagline\\}\\}, in the page's language when Translations has it."} =>
      "A short line about the site. SEO tags read it as {{site.tagline}}, in the page's language when Translations has it.",
    {"default",
     "Background jobs are not rescued after a restart: an email or a notification interrupted by one stays unsent. Add lifeline: [rescue_after: \\{30, :minutes\\}] to the app's Oban config."} =>
      "Background jobs are not rescued after a restart: an email or a notification interrupted by one stays unsent. Add lifeline: [rescue_after: {30, :minutes}] to the app's Oban config.",
    {"default", "This handler has no code. It must end in \\{:noreply, socket\\}."} =>
      "This handler has no code. It must end in {:noreply, socket}.",
    {"default",
     "Not in any installed icon set — it will still be written as you typed it. \\{…\\} keeps an expression."} =>
      "Not in any installed icon set — it will still be written as you typed it. {…} keeps an expression.",
    {"default",
     "Saved with nonce=\\{csp_nonce()\\}, this page's security nonce, so the browser applies it."} =>
      "Saved with nonce={csp_nonce()}, this page's security nonce, so the browser applies it.",
    {"default",
     "Search results may show its rating as stars. A rating can name a variable, such as \\{\\{post.rating\\}\\}."} =>
      "Search results may show its rating as stars. A rating can name a variable, such as {{post.rating}}.",
    {"default",
     "Utilities are Tailwind class names — a \\{ \\} or ; belongs in this element's CSS."} =>
      "Utilities are Tailwind class names — a { } or ; belongs in this element's CSS.",
    {"default", "Write a list of objects: [ \\{ \"@type\": … \\} ]."} =>
      "Write a list of objects: [ { \"@type\": … } ].",
    {"default", "{{.interface}}"} => ".interface",
    {"default", "{{.markup}}"} => ".markup",
    {"default", "{{.properties}}"} => ".properties",
    {"default", "{{.slots}}"} => ".slots",
    {"mishka_gervaz",
     "A title replaces the page's title; meta and link tags each replace the default with the same name. A value may name a variable such as \\{\\{page.title\\}\\}."} =>
      "A title replaces the page's title; meta and link tags each replace the default with the same name. A value may name a variable such as {{page.title}}.",
    {"mishka_gervaz",
     "Each one becomes an allow_upload/3 the page calls when a visitor opens it. Use the name in a file field: live and upload=\\{@uploads.<name>\\}."} =>
      "Each one becomes an allow_upload/3 the page calls when a visitor opens it. Use the name in a file field: live and upload={@uploads.<name>}."
  }

  test "the catalogue's words with a literal brace are the ones listed here" do
    assert Enum.sort(with_literal_braces()) == Enum.sort(Map.keys(@as_written))
  end

  test "each is a valid MessageFormat 2 message, not one shown raw for failing to parse" do
    for {_domain, msgid} <- Map.keys(@as_written) do
      assert {:ok, _message} = Localize.Message.parse(msgid), msgid
    end
  end

  for language <- ["en", "ar"] do
    test "each reads as it is written through the site's backend, in #{language}" do
      :ok = Languages.speak(unquote(language))

      log =
        capture_log(fn ->
          for {{domain, msgid}, written} <- @as_written do
            assert Localized.unmark(Gettext.dgettext(MishkaCmsWeb.Gettext, domain, msgid)) ==
                     written

            assert Localized.plain(domain, msgid, []) == written
          end
        end)

      refute log =~ "[warning]"
    end
  end

  test "a gervaz label or hint with one reads as it is written" do
    :ok = Languages.speak("en")

    for {{"mishka_gervaz", msgid}, written} <- @as_written do
      assert MishkaGervaz.Messages.translate_text(msgid) == written
    end
  end

  # A brace that is neither a `{$name}` or `%{name}` placeholder nor part of a `.input`/`.match`
  # message, which is MessageFormat 2 syntax throughout.
  defp with_literal_braces do
    for pot <- Path.wildcard(Application.app_dir(:mishka_cms, "priv/gettext/*.pot")),
        domain = Path.basename(pot, ".pot"),
        domain != "mishka_pay",
        message <- Expo.PO.parse_file!(pot).messages,
        msgid <- msgids(message),
        not String.starts_with?(msgid, "."),
        msgid
        |> String.replace(~r/\{\$\w+[^{}]*\}|%\{\w+\}/u, "")
        |> String.contains?(["{", "}"]),
        do: {domain, msgid}
  end

  defp msgids(%Expo.Message.Singular{msgid: msgid}), do: [IO.iodata_to_binary(msgid)]

  defp msgids(%Expo.Message.Plural{msgid: msgid, msgid_plural: plural}),
    do: [IO.iodata_to_binary(msgid), IO.iodata_to_binary(plural)]
end
