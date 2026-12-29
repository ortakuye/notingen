defmodule EAnyPanel.SkillPath.Nutrition.Catalogs.Satranc do
  @moduledoc "Youth-safe chess nutrition catalog. Focus, water, real food, sleep."
  @behaviour EAnyPanel.SkillPath.Nutrition.Catalog

  def activity_slug, do: "satranc"

  def spec do
    %{
      activity_slug: "satranc",
      pack_id: "chess",
      aliases: ~w(satranc satranç chess),
      label: "Satranç",
      note_title: "Beslenme",
      categories: [
        %{
          id: "calisma-oncesi",
          title: "Çalışma Öncesi",
          when: "Oturmadan önce",
          tip: "Su iç, küçük bir meyve veya yoğurt ye. Ağır öğün uykunu getirir.",
          foods: ["su", "meyve", "yoğurt"]
        },
        %{
          id: "calisma-sonrasi",
          title: "Çalışma Sonrası",
          when: "Bitince",
          tip: "Kalk, su iç, ev yemeğine geç. Beyin de yakıt ister.",
          foods: ["su", "ev yemeği"]
        },
        %{
          id: "turnuva",
          title: "Turnuva Günü",
          when: "Sabahtan tura",
          tip: "Dengeli kahvaltı, yanında su, arada küçük meyve.",
          foods: ["kahvaltı", "su", "meyve"]
        },
        %{
          id: "su-uyku",
          title: "Su ve Uyku",
          when: "Her gün",
          tip: "Su ve 9–10 saat uyku. Odak ve sabır buradan gelir.",
          foods: ["su", "9–10 saat uyku"]
        },
        %{
          id: "dikkat",
          title: "Süper Güçlerini Yavaşlatanlar",
          when: "Dikkat",
          tip: "Enerji içeceği yok. Şekerli içecek yerine su seç.",
          foods: ["su"],
          instead_of: ["enerji içeceği", "şekerli içecek"]
        }
      ],
      daily_items: [
        %{id: "water", label: "Suyumu içtim"},
        %{id: "produce", label: "Meyve yedim"},
        %{id: "sleep", label: "Erken uyudum"}
      ],
      path_tips: %{},
      default_tip: %{
        path_id: "genel",
        title: "Satranç ipucu",
        body: "Su iç, gerçek yemek ye, iyi uyu. Sonraki hamle daha net gelir."
      }
    }
  end
end
