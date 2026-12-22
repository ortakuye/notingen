defmodule EAnyPanel.ContentTest do
  use EAnyPanel.DataCase, async: false

  alias EAnyPanel.{Accounts, Content, Reminders, Shopping}
  alias EAnyPanel.Content.{Migrate, Registry}

  defp user! do
    Accounts.create_user!(%{
      email: "content#{System.unique_integer([:positive])}@test.local",
      password: "Testing123!",
      role: "admin"
    })
  end

  test "registry exposes pluggable block types" do
    assert Registry.get!("todo").label() == "Yapılacak"
    refute Registry.shareable?("password")
    assert "checklist_item" in Registry.view_types(:shopping)
  end

  test "page from template creates reusable blocks" do
    user = user!()
    Content.ensure_builtins!()
    {:ok, page} = Content.create_from_template(user.id, "alisveris")
    blocks = Content.list_blocks(user.id, page.id)
    assert Enum.any?(blocks, &(&1.type == "checklist_item"))
    assert Content.page_markdown(user.id, page.id) =~ "Alışveriş"
  end

  test "SAP access template tags the note and keeps a source placeholder" do
    user = user!()
    Content.ensure_builtins!()
    {:ok, page} = Content.create_from_template(user.id, "sap-erisim")
    assert page.tags =~ "sap-erisim"
    md = Content.page_markdown(user.id, page.id)
    assert md =~ "SAP erişim / destek"
    assert md =~ "Bekleyen adım"
    assert md =~ "Ücret / karar"
    assert md =~ "Tarihçe"
    refute md =~ "password"
    assert EAnyPanel.Content.CaseTrack.last_history(page.body) == "Kayıt açıldı"
    assert EAnyPanel.Content.CaseTrack.pending_step(page.body) == "Sonraki adımı yaz"
    assert length(EAnyPanel.Hub.list_revisions(user.id, page.id)) <= 2
  end

  test "SAP case track reads inline history and fee lines" do
    body = "Durum: Acik\nUcret / karar: yok\nTarihce: kayit acildi\n- [ ] Yetkiyi kontrol et"
    assert EAnyPanel.Content.CaseTrack.fee_decision(body) == "yok"
    assert EAnyPanel.Content.CaseTrack.last_history(body) == "kayit acildi"
    assert EAnyPanel.Content.CaseTrack.pending_step(body) == "Yetkiyi kontrol et"
  end

  test "views list open todos and shopping items" do
    user = user!()
    {:ok, _} = Content.add_todo(user.id, "Ara", DateTime.utc_now())
    {:ok, _} = Content.add_shopping_item(user.id, "Süt", "2")
    assert Enum.any?(Content.list_view(user.id, "todos"), &(&1.attrs["text"] == "Ara"))
    assert Enum.any?(Content.list_view(user.id, "shopping"), &(&1.attrs["text"] == "Süt"))
  end

  test "legacy migration copies reminders and shopping losslessly" do
    user = user!()
    past = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.truncate(:second)
    {:ok, rem} = Reminders.create(user.id, %{"title" => "Toplantı", "due_at" => past})
    {:ok, _list} = Shopping.create_list(user.id, %{"name" => "Market"})
    {:ok, item} = Shopping.add_item(user.id, "Market", %{"name" => "Ekmek", "quantity" => "1"})

    result = Migrate.run_for_user(user.id)
    assert elem(result.reminders, 1) >= 1
    assert elem(result.shopping, 1) >= 1

    todos = Content.list_view(user.id, "todos", open_only: false)
    assert Enum.any?(todos, &(&1.legacy_id == rem.id))
    shop = Content.list_view(user.id, "shopping", open_only: false)
    assert Enum.any?(shop, &(&1.legacy_id == item.id))

    # source rows remain for rollback
    assert Reminders.get(user.id, rem.id)
    assert Enum.any?(Shopping.list_items(user.id), &(&1.id == item.id))
  end

  test "password blocks are never shareable" do
    user = user!()
    {:ok, page} = Content.create_page(user.id, %{"title" => "Kasalar"})

    {:ok, block} =
      Content.insert_block(user.id, page.id, %{
        "type" => "password",
        "attrs" => %{"title" => "Mail", "personal_password_id" => 1}
      })

    assert block.shareable == false
    assert EAnyPanel.Privacy.never_shareable?(block)
  end
end
