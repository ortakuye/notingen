defmodule EAnyPanel.SkillPath.Nutrition.Catalogs.Fitness do
  @moduledoc "Youth-safe fitness nutrition catalog. Same engine, different cards."
  @behaviour EAnyPanel.SkillPath.Nutrition.Catalog

  def activity_slug, do: "fitness"

  def spec do
    %{
      activity_slug: "fitness",
      pack_id: "fitness",
      aliases: ~w(fitness),
      label: "Fitness",
      note_title: "Beslenme",
      categories: [
        %{
          id: "antrenman-oncesi",
          title: "Hareket Öncesi",
          when: "1 saat önce",
          tip: "Hafif bir şey yeter. Muz veya yoğurt iyi gider.",
          foods: ["muz", "yoğurt"]
        },
        %{
          id: "antrenman-sonrasi",
          title: "Hareket Sonrası",
          when: "İlk 30–60 dakika",
          tip: "Su iç, sonra ev yemeği veya yoğurt ve meyve.",
          foods: ["su", "ev yemeği", "yoğurt", "meyve"]
        },
        %{
          id: "dinlenme",
          title: "Dinlenme Günü",
          when: "Hareket yokken",
          tip: "Normal öğünler, su ve erken uyku. Büyüme dinlenirken de sürer.",
          foods: ["ev yemeği", "su", "uyku"]
        },
        %{
          id: "su-uyku",
          title: "Su ve Uyku",
          when: "Her gün",
          tip: "Gün boyu su ve 9–10 saat uyku. Güç ve odak buradan gelir.",
          foods: ["su", "9–10 saat uyku"]
        },
        %{
          id: "dikkat",
          title: "Süper Güçlerini Yavaşlatanlar",
          when: "Dikkat",
          tip: "Enerji içeceği yok. Şekerli içecek yerine su ve meyve seç.",
          foods: ["su", "meyve"],
          instead_of: ["enerji içeceği", "şekerli içecek"]
        }
      ],
      daily_items: [
        %{id: "water", label: "Suyumu içtim"},
        %{id: "produce", label: "Meyve / sebze yedim"},
        %{id: "meal", label: "Öğünüm tamamdı"}
      ],
      path_tips: %{
        "fitness_evde" => %{
          path_id: "fitness_evde",
          title: "Evde ipucu",
          body: "Kısa hareketten önce su iç. Sonra bir meyve yeter."
        },
        "fitness_park" => %{
          path_id: "fitness_park",
          title: "Park ipucu",
          body: "Dışarı çıkmadan su al. Dönünce ev yemeği ye."
        },
        "fitness_salon" => %{
          path_id: "fitness_salon",
          title: "Salon ipucu",
          body: "Salondan önce hafif öğün, sonra su ve gerçek yemek."
        }
      },
      default_tip: %{
        path_id: "fitness_evde",
        title: "Fitness ipucu",
        body: "Su, gerçek yemek ve uyku. 1 tekrar bile olsa vücudun yakıta ihtiyaç duyar."
      }
    }
  end
end
