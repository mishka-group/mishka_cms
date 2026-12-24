# SPDX-FileCopyrightText: 2026 Mishka Group contributors <https://github.com/mishka-group/mishka_cms/graphs/contributors>
#
# SPDX-License-Identifier: Apache-2.0

defmodule MishkaCms.Test.AnExtension do
  @moduledoc """
  The domains of an extension the host has never heard of: `WithApi` declares a JSON:API with one
  route, `WithoutApi` declares none.
  """

  defmodule Thing do
    @moduledoc false
    use Ash.Resource,
      domain: MishkaCms.Test.AnExtension.WithApi,
      extensions: [AshJsonApi.Resource]

    json_api do
      type "thing"
    end

    actions do
      defaults [:read]
    end

    attributes do
      uuid_primary_key :id
    end
  end

  defmodule WithApi do
    @moduledoc false
    use Ash.Domain, extensions: [AshJsonApi.Domain], validate_config_inclusion?: false

    json_api do
      prefix "/v1"

      routes do
        base_route "/tenant/admin/an-extension/thing", MishkaCms.Test.AnExtension.Thing do
          index :read
        end
      end
    end

    resources do
      resource MishkaCms.Test.AnExtension.Thing
    end
  end

  defmodule WithoutApi do
    @moduledoc false
    use Ash.Domain, validate_config_inclusion?: false

    resources do
    end
  end
end
