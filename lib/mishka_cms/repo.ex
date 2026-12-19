# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.Repo do
  use AshPostgres.Repo,
    otp_app: :mishka_cms

  alias MishkaCmsCore.Runtime.Handlers.BootHandler

  # The migration generator installs these: the host's own, then every Postgres extension an
  # installed extension declares in its application env (`postgres_extensions`), so a package's
  # tables get what they need (Mishka Automation's Knowledge, pgvector) without its name here.
  @impl true
  def installed_extensions, do: BootHandler.postgres_extensions(["ash-functions", "citext"])

  # Don't open unnecessary transactions
  # will default to `false` in 4.0
  @impl true
  def prefer_transaction? do
    false
  end

  @impl true
  def min_pg_version do
    %Version{major: 16, minor: 9, patch: 0}
  end
end
