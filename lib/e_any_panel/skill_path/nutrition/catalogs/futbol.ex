defmodule EAnyPanel.SkillPath.Nutrition.Catalogs.Futbol do
  @moduledoc "First built-in nutrition catalog: youth football (`futbol`)."
  @behaviour EAnyPanel.SkillPath.Nutrition.Catalog

  def activity_slug, do: "futbol"

  def spec do
    %{
      activity_slug: "futbol",
      pack_id: "football",
      aliases: ~w(futbol football),
      label: "Futbol",
      note_title: "Beslenme",
      categories: categories(),
      daily_items: daily_items(),
      path_tips: path_tips(),
      default_tip: default_tip()
    }
  end

  defp categories do
    [
      %{
        id: "antrenman-oncesi",
        title: "Antrenman Öncesi",
        when: "1–2 saat önce",
        tip: "Hafif enerji yeter. Muz, tam buğday ekmek ve peynir veya yulaf iyi gider.",
        foods: ["muz", "tam buğday ekmek ve peynir", "yulaf"]
      },
      %{
        id: "antrenman-sonrasi",
        title: "Antrenman Sonrası",
        when: "İlk 30–60 dakika",
        tip: "Toparlanmak için süt, yoğurt veya ayran; yumurta; ev yemeği ve meyve.",
        foods: ["süt / yoğurt / ayran", "yumurta", "ev yemeği", "meyve"]
      },
      %{
        id: "mac-gunu",
        title: "Maç Günü",
        when: "Sabahtan maça",
        tip: "Dengeli kahvaltı, maç öncesi hafif öğün, devre arasında yudum yudum su.",
        foods: ["dengeli kahvaltı", "hafif öğün", "yudum yudum su"]
      },
      %{
        id: "su-uyku",
        title: "Su ve Uyku",
        when: "Her gün",
        tip: "Gün boyu düzenli su ve 9–10 saat uyku. Büyüme, hız ve odak buradan gelir.",
        foods: ["su", "9–10 saat uyku"]
      },
      %{
        id: "dikkat",
        title: "Süper Güçlerini Yavaşlatanlar",
        when: "Dikkat",
        tip:
          "Enerji içeceği yok. Gazlı veya şekerli içecek ve maç öncesi ağır kızartma yerine su, meyve ve ev yemeği seç.",
        foods: ["su", "meyve", "ev yemeği"],
        instead_of: ["enerji içeceği", "gazlı içecek", "şekerli içecek", "ağır kızartma", "cips"]
      }
    ]
  end

  defp daily_items do
    [
      %{id: "water", label: "Suyumu içtim"},
      %{id: "produce", label: "Meyve / sebze yedim"},
      %{id: "meal", label: "Antrenman öğünüm tamamdı"}
    ]
  end

  defp path_tips do
    %{
      "arda_guler" => %{
        path_id: "arda_guler",
        title: "Arda yolu ipucu",
        body: "Çeviklik ve oyun zekâsı için su iç, ceviz veya meyve ye. Küçük, akıllı yakıt."
      },
      "cristiano_ronaldo" => %{
        path_id: "cristiano_ronaldo",
        title: "Ronaldo yolu ipucu",
        body: "Güç, zıplama ve disiplin için uyu, su iç, gerçek yemek ye. Her gün aynı özen."
      },
      "genel" => default_tip()
    }
  end

  defp default_tip do
    %{
      path_id: "genel",
      title: "Genel yol ipucu",
      body:
        "Dengeli büyüme ve enerji için su, gerçek yemek ve iyi uyku. Acele yok, her gün biraz."
    }
  end
end
