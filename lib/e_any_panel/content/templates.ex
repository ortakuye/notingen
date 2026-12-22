defmodule EAnyPanel.Content.Templates do
  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Content.Template

  @builtins [
    %{
      slug: "alisveris",
      title: "Alışveriş listesi",
      description: "Kontrollü liste satırları",
      blocks: [
        %{"type" => "heading", "attrs" => %{"text" => "Alışveriş", "level" => 1}},
        %{"type" => "checklist_item", "attrs" => %{"text" => "Süt", "quantity" => "1"}},
        %{"type" => "checklist_item", "attrs" => %{"text" => "Ekmek", "quantity" => "1"}}
      ]
    },
    %{
      slug: "yapilacaklar",
      title: "Yapılacaklar",
      description: "Son tarihli yapılacaklar",
      blocks: [
        %{"type" => "heading", "attrs" => %{"text" => "Yapılacaklar", "level" => 1}},
        %{"type" => "todo", "attrs" => %{"text" => "İlk görev", "recurrence" => "none"}}
      ]
    },
    %{
      slug: "gunluk",
      title: "Günlük",
      description: "Günün notu",
      blocks: [
        %{"type" => "heading", "attrs" => %{"text" => "Günlük", "level" => 1}},
        %{"type" => "paragraph", "attrs" => %{"text" => ""}},
        %{"type" => "todo", "attrs" => %{"text" => "Bugün yapılacak", "recurrence" => "none"}}
      ]
    },
    %{
      slug: "toplanti",
      title: "Toplantı notu",
      description: "Gündem ve aksiyonlar",
      blocks: [
        %{"type" => "heading", "attrs" => %{"text" => "Toplantı", "level" => 1}},
        %{"type" => "paragraph", "attrs" => %{"text" => "Gündem:"}},
        %{"type" => "todo", "attrs" => %{"text" => "Aksiyon", "recurrence" => "none"}}
      ]
    },
    %{
      slug: "sap-erisim",
      title: "SAP erişim / destek",
      description: "Durum, kaynak, bekleyen adım, ücret/karar ve tarihçe",
      blocks: [
        %{"type" => "heading", "attrs" => %{"text" => "SAP erişim / destek", "level" => 1}},
        %{"type" => "heading", "attrs" => %{"text" => "Durum", "level" => 2}},
        %{"type" => "paragraph", "attrs" => %{"text" => "Açık"}},
        %{"type" => "heading", "attrs" => %{"text" => "Kaynak", "level" => 2}},
        %{
          "type" => "paragraph",
          "attrs" => %{
            "text" => "https://ornek.destek/kayit (şifre, token veya aktivasyon bağlantısı yazma)"
          }
        },
        %{"type" => "heading", "attrs" => %{"text" => "Bekleyen adım", "level" => 2}},
        %{"type" => "todo", "attrs" => %{"text" => "Sonraki adımı yaz", "recurrence" => "none"}},
        %{"type" => "heading", "attrs" => %{"text" => "Ücret / karar", "level" => 2}},
        %{"type" => "paragraph", "attrs" => %{"text" => "(varsa yaz)"}},
        %{"type" => "heading", "attrs" => %{"text" => "Tarihçe", "level" => 2}},
        %{"type" => "paragraph", "attrs" => %{"text" => "- Kayıt açıldı"}}
      ]
    }
  ]

  def seed_builtins! do
    Enum.each(@builtins, fn spec ->
      case Repo.one(
             from t in Template, where: t.builtin == true and t.slug == ^spec.slug, limit: 1
           ) do
        nil ->
          %Template{user_id: nil}
          |> Template.changeset(%{
            slug: spec.slug,
            title: spec.title,
            description: spec.description,
            builtin: true,
            blocks: %{"items" => spec.blocks}
          })
          |> Repo.insert!()

        _ ->
          :ok
      end
    end)

    :ok
  end

  def list(user_id) do
    seed_builtins!()

    Repo.all(
      from t in Template,
        where: t.builtin == true or t.user_id == ^user_id,
        order_by: [desc: t.builtin, asc: t.title]
    )
  end

  def get!(user_id, slug) do
    seed_builtins!()

    Repo.one!(
      from t in Template,
        where: t.slug == ^slug and (t.builtin == true or t.user_id == ^user_id),
        limit: 1
    )
  end

  def blocks_for(user_id, slug) do
    tpl = get!(user_id, slug)
    Map.get(tpl.blocks || %{}, "items") || []
  end
end
