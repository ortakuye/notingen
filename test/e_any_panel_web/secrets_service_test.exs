defmodule EAnyPanelWeb.SecretsServiceTest do
  use ExUnit.Case, async: true
  alias EAnyPanelWeb.SecretsService

  test "reports not configured without machine identity credentials" do
    assert {:error, :not_configured} = SecretsService.healthcheck()
  end
end
