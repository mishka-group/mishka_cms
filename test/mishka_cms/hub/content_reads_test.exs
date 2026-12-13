# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.Hub.ContentReadsTest do
  @moduledoc """
  The reads of Blog and Document through the MCP hub's door (`MishkaAutomation.Hub.Call`), with
  the three extensions installed together as a site runs them:

    * a site admin's key and a master's key each read the key site's posts, categories, tags,
      documents and pages, and none of another site's;
    * a user of another site reads nothing of this site's rows, on its own site or on this one;
    * a read-only key (one an admin issued) reaches no tool that changes a post or a document;
    * what an answer says carries no bidi isolate marks (U+2066 to U+2069).

  The asserts are on shape and isolation, not on sentences, which are translated.

  `async: false`: the hub's tools are plugins on global events and the settings cache is the node's.
  """
  use MishkaCms.DataCase, async: false
  use MishkaAutomation.Test.HubToolCase

  import MishkaCmsCore.Test.Text, only: [unmarked: 1]

  alias MishkaAutomation.Hub.{Auth, Call}
  alias MishkaAutomation.HubClient

  @moduletag :capture_log

  @keys "admin:dashboard:automation:hub:keys"
  @needs [
    "admin:dashboard:blog:post",
    "admin:dashboard:document:workspace",
    "admin:dashboard:document:section"
  ]
  @reads ~w(blog:blog_post:read blog:collection:read blog:tag:read
            document:workspace:read document:section:read)
  @writes ~w(blog:blog_post:create blog:blog_post:update blog:blog_post:publish
             document:workspace:create document:workspace:update document:section:update)

  setup do
    people = people!(@needs ++ [@keys], apps: [:mishka_blog, :mishka_document])
    %{site: site, other: other} = people

    now = DateTime.utc_now()

    rows =
      for owner <- [site, other], into: %{} do
        post =
          create_blog_post!(site_id: owner.id, status: :published, published_at: now)

        workspace = create_workspace!(site_id: owner.id)
        section = create_section!(site_id: owner.id)

        {owner.id,
         %{
           "blog:blog_post:read" => post.id,
           "document:workspace:read" => workspace.id,
           "document:section:read" => section.id
         }}
      end

    Map.merge(people, %{rows: rows})
  end

  defp signed_in(site, key, group \\ "all") do
    Plug.Test.conn(:post, "/mcp/#{group}")
    |> Plug.Conn.assign(:current_site, site)
    |> Plug.Conn.put_req_header("authorization", "Bearer " <> key.__metadata__.token)
    |> Auth.caller(group)
  end

  defp issue!(user, site, read_only) do
    HubClient
    |> Ash.Changeset.for_create(
      :issue,
      %{name: "agent-#{System.unique_integer([:positive])}", group: "all", read_only: read_only},
      actor: user,
      tenant: site.id
    )
    |> Ash.create!()
  end

  defp read(caller, name), do: caller |> call_tool(name) |> assert_allowed()

  defp strings(term) when is_binary(term), do: [term]
  defp strings(term) when is_map(term), do: term |> Map.values() |> Enum.flat_map(&strings/1)
  defp strings(term) when is_list(term), do: Enum.flat_map(term, &strings/1)
  defp strings(_term), do: []

  test "the catalogue holds each read, and each is a read", %{admin: admin, site: site} do
    tools = MishkaAutomation.Hub.Catalog.tools()

    for name <- @reads do
      assert %{risk: :read} = Enum.find(tools, &(&1.name == name)), "#{name} is not a read tool"
    end

    for name <- @writes do
      assert %{risk: risk} = Enum.find(tools, &(&1.name == name)), "#{name} is not a tool"
      assert risk != :read
    end

    names = admin |> caller(site.id, group: "read") |> MishkaAutomation.Hub.Catalog.for("read")
    names = Enum.map(names, & &1.name)
    assert Enum.all?(@reads, &(&1 in names))
    refute Enum.any?(@writes, &(&1 in names))
  end

  test "a site admin and a master read the key site's rows and none of another site's", ctx do
    own = ctx.rows[ctx.site.id]
    theirs = ctx.rows[ctx.other.id]

    for user <- [ctx.admin, ctx.master], {name, id} <- own do
      answer = user |> caller(ctx.site.id) |> read(name)

      assert %{"records" => [_ | _], "more" => more} = answer
      assert is_boolean(more)
      assert id in record_ids(answer), "#{name} did not answer the site's row for #{user.email}"
      refute theirs[name] in record_ids(answer), "#{name} answered another site's row"
    end

    for user <- [ctx.admin, ctx.master], name <- @reads do
      assert %{"records" => rows, "more" => _more} = user |> caller(ctx.site.id) |> read(name)
      assert is_list(rows)
    end
  end

  test "a user of another site reads only their own site's rows, and none on this site's key",
       ctx do
    own = ctx.rows[ctx.site.id]
    theirs = ctx.rows[ctx.other.id]

    for {name, id} <- own do
      answer = ctx.stranger |> caller(ctx.other.id) |> read(name)
      assert theirs[name] in record_ids(answer)
      refute id in record_ids(answer)

      ctx.stranger |> caller(ctx.site.id) |> call_tool(name) |> assert_denied()
    end
  end

  test "an admin's read-only key reads, reaches no write, and signs in nowhere else", ctx do
    key = issue!(ctx.admin, ctx.site, true)
    assert {:ok, hub} = signed_in(ctx.site, key)
    assert hub.read_only

    for {name, id} <- ctx.rows[ctx.site.id] do
      assert id in record_ids(read(hub, name))
    end

    for name <- @writes do
      assert {:refused, :not_found} = Call.run(hub, name, %{"input" => %{}}),
             "#{name} reached a read-only key"
    end

    assert {:error, :unauthorized} = signed_in(ctx.other, key)
  end

  test "a read on a key of the group read answers the same rows", ctx do
    key =
      HubClient
      |> Ash.Changeset.for_create(
        :issue,
        %{name: "reader-#{System.unique_integer([:positive])}", group: "read", read_only: true},
        actor: ctx.admin,
        tenant: ctx.site.id
      )
      |> Ash.create!()

    assert {:ok, hub} = signed_in(ctx.site, key, "read")

    for {name, id} <- ctx.rows[ctx.site.id], do: assert(id in record_ids(read(hub, name)))
  end

  test "an answer carries no bidi isolate marks", ctx do
    for user <- [ctx.admin, ctx.master], name <- @reads do
      answer = user |> caller(ctx.site.id) |> read(name)

      for text <- strings(answer) do
        refute text =~ ~r/[\x{2066}-\x{2069}]/u, "#{name} answered a bidi mark: #{inspect(text)}"
        assert unmarked(text) == text
      end
    end
  end
end
