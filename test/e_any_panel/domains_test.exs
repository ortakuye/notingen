defmodule EAnyPanel.DomainsTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Domains, Infra, PersonalPasswords}
  alias EAnyPanel.Domains.{Import, Probe}
  alias EAnyPanel.Infra.Domain

  defp user! do
    Accounts.create_user!(%{
      email: "dom#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "creates a domain and computes days left" do
    user = user!()
    expires = Date.add(Date.utc_today(), 40)

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "Example.COM",
        "registrar" => "ExampleReg",
        "expires_on" => expires
      })

    assert domain.name == "example.com"
    loaded = Domains.get(user.id, domain.id)
    assert Domain.days_left(loaded, Date.utc_today()) == 40
    assert is_integer(loaded.note_id)
    note = EAnyPanel.Hub.get!(user.id, loaded.note_id)
    assert note.title == "example.com"
    assert note.kind == "note"
    assert Enum.any?(EAnyPanel.Content.list_blocks(user.id, note.id), &(&1.type == "domain"))
  end

  test "deleting the note removes the domain inventory row" do
    user = user!()
    {:ok, domain} = Domains.create(user.id, %{"name" => "gone.test"})
    {:ok, _} = EAnyPanel.Hub.delete(user.id, domain.note_id)
    assert Domains.get(user.id, domain.id) == nil
  end

  test "users cannot read each other's domains" do
    owner = user!()
    other = user!()
    {:ok, domain} = Domains.create(owner.id, %{"name" => "owner-only.test"})

    assert Domains.get(other.id, domain.id) == nil
    assert Domains.list(other.id) == []
  end

  test "links a vault record without storing a password on the domain" do
    user = user!()

    {:ok, password} =
      PersonalPasswords.create(user.id, %{
        "title" => "Registrar panel",
        "username" => "demo",
        "password" => "not-a-real-secret"
      })

    {:ok, account} =
      Domains.create_account(user.id, %{
        "company" => "ExampleReg",
        "login_email" => "login@example.test",
        "notify_email" => "billing@example.test",
        "personal_password_id" => password.id
      })

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "vault-link.test",
        "provider_account_id" => account.id,
        "personal_password_id" => password.id
      })

    public = Domains.public_map(Domains.get(user.id, domain.id))
    assert public.password_linked
    assert public.login_email == "login@example.test"
    refute Map.has_key?(public, :password)
    refute inspect(public) =~ "not-a-real-secret"
    assert public.note_id == domain.note_id
  end

  test "links a domain to a server and lists it from the host" do
    user = user!()
    {:ok, host} = Infra.create_host(user.id, %{"name" => "edge-1", "provider" => "other"})
    {:ok, domain} = Domains.create(user.id, %{"name" => "linked.test"})
    assert {:ok, _} = Domains.link_host(user.id, domain.id, host.id)
    assert [%{name: "linked.test"}] = Domains.domains_for_host(user.id, host.id)
  end

  test "cost summary keeps currencies apart and skips unknown prices" do
    user = user!()

    {:ok, _} =
      Domains.create(user.id, %{
        "name" => "paid.test",
        "renew_price" => "12.50",
        "currency" => "USD"
      })

    {:ok, _} = Domains.create(user.id, %{"name" => "unknown.test", "currency" => "TRY"})

    {:ok, _} =
      Infra.create_host(user.id, %{
        "name" => "box-a",
        "provider" => "other",
        "yearly_cost" => "100",
        "currency" => "EUR"
      })

    summary = Domains.cost_summary(user.id)
    assert Decimal.equal?(summary.domains["USD"], Decimal.new("12.50"))
    refute Map.has_key?(summary.domains, "TRY")
    assert Decimal.equal?(summary.hosts["EUR"], Decimal.new("100"))
    assert summary.unknown_domains == 1
  end

  test "renewal reminder is created once and moves when the date changes" do
    user = user!()
    expires = Date.add(Date.utc_today(), 20)

    {:ok, domain} =
      Domains.create(user.id, %{"name" => "remind.test", "expires_on" => expires})

    open = EAnyPanel.Reminders.list_open(user.id)
    assert Enum.count(open, &(&1.title == "Yenileme domain: remind.test")) == 1

    Domains.sync_reminders(user.id)
    open = EAnyPanel.Reminders.list_open(user.id)
    assert Enum.count(open, &(&1.title == "Yenileme domain: remind.test")) == 1

    {:ok, _} =
      Domains.update(user.id, domain.id, %{"expires_on" => Date.add(Date.utc_today(), 80)})

    updated =
      EAnyPanel.Reminders.list_open(user.id)
      |> Enum.find(&(&1.title == "Yenileme domain: remind.test"))

    assert updated.body =~ "90 gün"
  end

  test "probe rejects private and invalid names" do
    refute Probe.hostname?("localhost")
    refute Probe.public_target?("127.0.0.1")
    assert Probe.hostname?("example.com")
  end

  test "rdap parser reads expiration without inventing a registrar password" do
    parsed =
      Probe.parse_rdap(%{
        "events" => [%{"eventAction" => "expiration", "eventDate" => "2027-05-13T00:00:00Z"}],
        "entities" => []
      })

    assert parsed.expires_on == ~D[2027-05-13]
  end

  test "contact email stays off the login account until a membership is linked" do
    user = user!()

    {:ok, domain} =
      Domains.create(user.id, %{
        "name" => "contact-only.test",
        "registrar" => "ExampleReg",
        "contact_email" => "owner@example.test",
        "registrar_source" => "email",
        "expires_on" => Date.add(Date.utc_today(), 40),
        "expires_source" => "whois"
      })

    loaded = Domains.get(user.id, domain.id)
    assert loaded.contact_email == "owner@example.test"
    assert loaded.provider_account_id == nil
    assert Domains.account_identity(loaded) == :unknown
    assert Domains.unknown?(loaded)
    public = Domains.public_map(loaded)
    assert public.contact_email == "owner@example.test"
    assert public.username == nil
    assert public.login_email == nil
    refute public.account_known
    refute Map.has_key?(public, :password)
  end

  test "unknown filter and soon sort keep missing fields visible" do
    user = user!()
    soon = Date.add(Date.utc_today(), 20)
    later = Date.add(Date.utc_today(), 200)

    {:ok, _} =
      Domains.create(user.id, %{
        "name" => "later.test",
        "registrar" => "ExampleReg",
        "expires_on" => later
      })

    {:ok, missing} = Domains.create(user.id, %{"name" => "missing.test"})

    {:ok, account} =
      Domains.create_account(user.id, %{
        "company" => "ExampleReg",
        "username" => "panel-user",
        "login_email" => "login@example.test"
      })

    {:ok, _} =
      Domains.create(user.id, %{
        "name" => "soon.test",
        "registrar" => "ExampleReg",
        "expires_on" => soon,
        "provider_account_id" => account.id
      })

    names = Enum.map(Domains.list(user.id), & &1.name)
    assert names == ["soon.test", "missing.test", "later.test"]

    unknown = Domains.list(user.id, filter: "unknown") |> Enum.map(& &1.name)
    assert "missing.test" in unknown
    assert "later.test" in unknown
    refute "soon.test" in unknown

    soon_names = Domains.list(user.id, filter: "soon") |> Enum.map(& &1.name)
    assert soon_names == ["soon.test"]
    assert Domains.get(user.id, missing.id).registrar == nil
  end

  test "csv preview flags duplicates and ignores password columns" do
    user = user!()
    {:ok, _} = Domains.create(user.id, %{"name" => "already.test"})

    csv = """
    domain,registrar,expires_on,password
    already.test,ExampleReg,2027-01-01,should-not-import
    fresh.test,ExampleReg,13.05.2027,should-not-import
    """

    {:ok, preview} = Import.preview(user.id, "envanter.csv", csv)
    already = Enum.find(preview, &(&1.name == "already.test"))
    fresh = Enum.find(preview, &(&1.name == "fresh.test"))
    assert already.duplicate?
    refute fresh.duplicate?
    refute inspect(preview) =~ "should-not-import"
  end
end
