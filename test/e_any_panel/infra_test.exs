defmodule EAnyPanel.InfraTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Infra}

  defp admin! do
    Accounts.create_user!(%{
      email: "infra#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "ensure_defaults seeds one Kimsufi host with grouped services" do
    user = admin!()
    hosts = Infra.ensure_defaults!(user.id)
    assert length(hosts) == 1
    host = hd(hosts)
    assert host.name == "Kimsufi"
    assert host.metrics_url =~ "netdata"
    groups = Infra.services_by_group(host)
    assert Enum.any?(groups, fn {g, _} -> g == "İzleme" end)
    assert Enum.any?(groups, fn {g, _} -> g == "NOTINGEN" end)
    # idempotent
    assert length(Infra.ensure_defaults!(user.id)) == 1
  end

  test "owner isolation on get_host" do
    a = admin!()
    b = admin!()
    [host | _] = Infra.ensure_defaults!(a.id)
    assert Infra.get_host(b.id, host.id) == nil
  end
end
