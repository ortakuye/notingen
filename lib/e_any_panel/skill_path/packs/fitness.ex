defmodule EAnyPanel.SkillPath.Packs.Fitness do
  @moduledoc "Fitness pack: 1-rep micro-habits for home, park and gym."
  @behaviour EAnyPanel.SkillPath.Pack

  def id, do: "fitness"

  def spec do
    %{
      id: "fitness",
      activity_slug: "fitness",
      label: "Fitness",
      playable?: true,
      progression: "reps",
      default_path: "fitness_evde",
      note_tag: "Fitness",
      note_category: "fitness",
      rep_ladder: [1, 2, 3, 5, 8, 10, 15, 20],
      profile_fields: profile_fields(),
      history_fields: ~w(height_cm weight_kg weekly_hours),
      skill_axes: skill_axes(),
      environments: environments(),
      durations: [5, 10, 15, 20, 30],
      focus_areas: focus_areas(),
      idols: [],
      moves: moves(),
      units: units(),
      weekly_challenge_ids: ~w(evde-sinav park-barfiks salon-itis),
      idol_paths: idol_paths()
    }
  end

  defp profile_fields do
    [
      %{id: "height_cm", label: "Boy (cm)", type: "number", required?: false, history?: true},
      %{id: "weight_kg", label: "Kilo (kg)", type: "number", required?: false, history?: true},
      %{
        id: "weekly_hours",
        label: "Haftalık saat",
        type: "number",
        required?: false,
        history?: true
      },
      %{id: "short_goal", label: "Kısa hedef", type: "text", required?: false}
    ]
  end

  defp skill_axes do
    [
      %{id: "push", label: "İtiş"},
      %{id: "pull", label: "Çekiş"},
      %{id: "legs", label: "Bacak"},
      %{id: "core", label: "Core"},
      %{id: "mobility", label: "Mobilite"},
      %{id: "habit", label: "Alışkanlık"}
    ]
  end

  defp environments do
    [
      %{id: "fitness_evde", label: "Evde Fitness", quiet?: true, space: "small"},
      %{id: "fitness_park", label: "Sokakta / Parkta", quiet?: false, space: "medium"},
      %{id: "fitness_salon", label: "Spor Salonunda", quiet?: false, space: "large"}
    ]
  end

  defp focus_areas do
    [
      %{id: "itis", label: "İtiş", axis: "push"},
      %{id: "cekis", label: "Çekiş", axis: "pull"},
      %{id: "bacak", label: "Bacak", axis: "legs"},
      %{id: "core", label: "Core", axis: "core"},
      %{id: "mobilite", label: "Mobilite", axis: "mobility"}
    ]
  end

  defp units do
    [
      %{
        id: "fitness_evde",
        title: "Evde Fitness · ekipmansız",
        node_ids: ~w(evde-sinav evde-mekik evde-squat evde-plank evde-mobilite)
      },
      %{
        id: "fitness_park",
        title: "Sokakta / Parkta · bank ve barfiks",
        node_ids: ~w(park-bank-sinav park-barfiks park-squat park-adim)
      },
      %{
        id: "fitness_salon",
        title: "Spor Salonunda · hafif başlangıç",
        node_ids: ~w(salon-itis salon-cekis salon-bacak salon-core)
      }
    ]
  end

  defp moves do
    [
      move(
        "evde-sinav",
        "Şınav",
        "fitness_evde",
        "push",
        "sinav",
        1,
        "1 şınav",
        ["Eller omuz altında.", "Gövde düz.", "1 kez in, 1 kez kalk."],
        "1 tekrar yeter. Diz üstü de sayılır.",
        "şınav",
        "diz üstü şınav"
      ),
      move(
        "evde-mekik",
        "Mekik",
        "fitness_evde",
        "core",
        "mekik",
        1,
        "1 mekik",
        ["Sırt üstü yat.", "Omuzları yerden kaldır.", "Yavaşça in."],
        "Boynu çekme. 1 mekik yeter.",
        "mekik",
        "yarım mekik"
      ),
      move(
        "evde-squat",
        "Squat",
        "fitness_evde",
        "legs",
        "squat",
        1,
        "1 squat",
        ["Ayaklar omuz genişliğinde.", "Kalçayı geriye al.", "Kontrollü kalk."],
        "Dizler ayak ucunu geçmesin.",
        "squat",
        "yarım squat"
      ),
      move(
        "evde-plank",
        "Duvar plankı",
        "fitness_evde",
        "core",
        "plank",
        10,
        "10 saniye duvar plankı",
        ["Eller duvarda.", "Gövde düz.", "Kısa tut, nefes al."],
        "Süre kısa kalsın. 10 saniye yeter.",
        "saniye duvar plankı",
        "daha dik duvar plankı",
        [10, 15, 20, 25, 30, 40, 45, 60]
      ),
      move(
        "evde-mobilite",
        "Kısa mobilite",
        "fitness_evde",
        "mobility",
        "mobilite",
        1,
        "1 mobilite turu",
        ["Omuz çevir.", "Kalça aç.", "Baldır esnet."],
        "Yavaş ve ağrısız olsun.",
        "mobilite turu",
        "sadece omuz çevirme"
      ),
      move(
        "park-bank-sinav",
        "Bank şınavı",
        "fitness_park",
        "push",
        "bank-sinav",
        1,
        "1 bank şınavı",
        ["Eller bankta.", "Gövde düz.", "1 kez in, kalk."],
        "Bank kaymasın. 1 tekrar yeter.",
        "bank şınavı",
        "daha yüksek bank veya diz üstü"
      ),
      move(
        "park-barfiks",
        "Barfiks asılma",
        "fitness_park",
        "pull",
        "barfiks",
        1,
        "1 barfiks asılma",
        ["Barı tut.", "Omuzları kulaktan uzak tut.", "1 saniye asıl veya 1 çekiş dene."],
        "Zıplama. Asılmak da sayılır.",
        "barfiks asılma",
        "ayaklar yerde kısa asılma"
      ),
      move(
        "park-squat",
        "Park squat",
        "fitness_park",
        "legs",
        "squat",
        1,
        "1 park squat",
        ["Açık alanda dur.", "Kalçayı geriye al.", "1 kez kalk."],
        "Zemin düz olsun.",
        "park squat",
        "yarım squat"
      ),
      move(
        "park-adim",
        "Bank adım-çıkış",
        "fitness_park",
        "legs",
        "adim",
        1,
        "1 bank adım-çıkış",
        ["Bir ayağı banka koy.", "Yukarı çık.", "Kontrollü in."],
        "Diz içeri kaçmasın.",
        "bank adım-çıkış",
        "daha alçak basamak"
      ),
      move(
        "salon-itis",
        "Hafif itiş",
        "fitness_salon",
        "push",
        "itis",
        1,
        "1 set · 1 tekrar hafif itiş",
        ["Hafif makine veya boş bar seç.", "Omuzları kilitleme.", "1 tekrar yeter."],
        "Ağırlık utandırmasın. En hafif ayar.",
        "tekrar hafif itiş",
        "daha hafif itiş veya boş bar",
        nil,
        [1, 1, 1, 1, 2, 2, 3, 3]
      ),
      move(
        "salon-cekis",
        "Hafif çekiş",
        "fitness_salon",
        "pull",
        "cekis",
        1,
        "1 set · 1 tekrar hafif çekiş",
        ["Otur, göğsü aç.", "Kolu kendine çek.", "1 tekrar yeter."],
        "Sırtı yuvarlama.",
        "tekrar hafif çekiş",
        "daha hafif çekiş",
        nil,
        [1, 1, 1, 1, 2, 2, 3, 3]
      ),
      move(
        "salon-bacak",
        "Hafif bacak",
        "fitness_salon",
        "legs",
        "bacak",
        1,
        "1 set · 1 tekrar hafif bacak",
        ["Makineye otur.", "Topuklarla it.", "1 tekrar yeter."],
        "Dizleri kilitleme.",
        "tekrar hafif bacak",
        "daha hafif bacak veya boş squat",
        nil,
        [1, 1, 1, 1, 2, 2, 3, 3]
      ),
      move(
        "salon-core",
        "Hafif core",
        "fitness_salon",
        "core",
        "core",
        1,
        "1 set · 1 tekrar hafif core",
        ["Sırtı yere koy veya makineye otur.", "Karnı sık.", "1 tekrar yeter."],
        "Nefesi tutma.",
        "tekrar hafif core",
        "daha kısa core sıkması",
        nil,
        [1, 1, 1, 1, 2, 2, 3, 3]
      )
    ]
  end

  defp idol_paths do
    [
      %{
        id: "fitness_evde",
        idol_id: nil,
        title: "Evde Fitness",
        slogan: "Ekipmansız · 1 şınav, 1 mekik, 1 squat",
        kind: "environment",
        steps: evde_steps()
      },
      %{
        id: "fitness_park",
        idol_id: nil,
        title: "Sokakta / Parkta",
        slogan: "Bank, barfiks, açık alan · 1 tekrar",
        kind: "environment",
        steps: park_steps()
      },
      %{
        id: "fitness_salon",
        idol_id: nil,
        title: "Spor Salonunda",
        slogan: "Hafif makine · 1 set, düşük tekrar",
        kind: "environment",
        steps: salon_steps()
      }
    ]
  end

  defp evde_steps do
    [
      path_step("evde-l1-sinav", "evde-sinav", "1 şınav", 1, "şınav", "diz üstü şınav"),
      path_step("evde-l2-mekik", "evde-mekik", "1 mekik", 2, "mekik", "yarım mekik"),
      path_step("evde-l3-squat", "evde-squat", "1 squat", 3, "squat", "yarım squat"),
      path_step(
        "evde-l4-plank",
        "evde-plank",
        "Kısa duvar plankı",
        4,
        "saniye duvar plankı",
        "daha dik duvar plankı",
        [10, 15, 20, 25, 30, 40, 45, 60]
      ),
      path_step(
        "evde-l5-mobilite",
        "evde-mobilite",
        "Kısa mobilite",
        5,
        "mobilite turu",
        "sadece omuz çevirme"
      )
    ]
  end

  defp park_steps do
    [
      path_step(
        "park-l1-bank-sinav",
        "park-bank-sinav",
        "1 bank şınavı",
        1,
        "bank şınavı",
        "daha yüksek bank veya diz üstü"
      ),
      path_step(
        "park-l2-barfiks",
        "park-barfiks",
        "1 barfiks asılma",
        2,
        "barfiks asılma",
        "ayaklar yerde kısa asılma"
      ),
      path_step("park-l3-squat", "park-squat", "1 park squat", 3, "park squat", "yarım squat"),
      path_step(
        "park-l4-adim",
        "park-adim",
        "1 bank adım-çıkış",
        4,
        "bank adım-çıkış",
        "daha alçak basamak"
      )
    ]
  end

  defp salon_steps do
    sets = [1, 1, 1, 1, 2, 2, 3, 3]

    [
      path_step(
        "salon-l1-itis",
        "salon-itis",
        "Hafif itiş",
        1,
        "tekrar hafif itiş",
        "daha hafif itiş veya boş bar",
        nil,
        sets
      ),
      path_step(
        "salon-l2-cekis",
        "salon-cekis",
        "Hafif çekiş",
        2,
        "tekrar hafif çekiş",
        "daha hafif çekiş",
        nil,
        sets
      ),
      path_step(
        "salon-l3-bacak",
        "salon-bacak",
        "Hafif bacak",
        3,
        "tekrar hafif bacak",
        "daha hafif bacak veya boş squat",
        nil,
        sets
      ),
      path_step(
        "salon-l4-core",
        "salon-core",
        "Hafif core",
        4,
        "tekrar hafif core",
        "daha kısa core sıkması",
        nil,
        sets
      )
    ]
  end

  defp path_step(id, move_id, title, level, rep_unit, easier, ladder \\ nil, sets_ladder \\ nil) do
    %{
      id: id,
      move_id: move_id,
      title: title,
      level: level,
      minutes: 3,
      reps: 1,
      target: "Bugünkü hedef: 1 #{rep_unit}",
      tip: "1 tekrar yeter. Yaptıkça artsın.",
      easier: "Kolay adım: #{easier}.",
      rep_unit: rep_unit,
      easier_move: easier,
      ladder: ladder,
      sets_ladder: sets_ladder
    }
  end

  defp move(
         id,
         title,
         env,
         axis,
         diagram,
         reps,
         target,
         steps,
         tip,
         rep_unit,
         easier,
         ladder \\ nil,
         sets_ladder \\ nil
       ) do
    %{
      id: id,
      title: title,
      environment: env,
      environments: [env],
      axis: axis,
      diagram: diagram,
      reps: reps,
      target: target,
      steps: steps,
      tip: tip,
      youtube_id: youtube_id(id),
      youtube_query: "#{title} beginner form",
      home_safe?: env == "fitness_evde",
      quiet?: env == "fitness_evde",
      kind: move_kind(axis),
      rep_unit: rep_unit,
      easier_move: easier,
      ladder: ladder,
      sets_ladder: sets_ladder
    }
  end

  defp move_kind(axis) when axis in ~w(mobility habit), do: "condition"
  defp move_kind(_), do: "skill"

  # Verified tutorial IDs from docs/fitness-media/manifest.json
  defp youtube_id("evde-sinav"), do: "RyzxRrBHn7k"
  defp youtube_id("evde-mekik"), do: "PL0qkUkWTZk"
  defp youtube_id("evde-squat"), do: "EI2kwv_jmMY"
  defp youtube_id("evde-plank"), do: "3ZRCc_B-6H4"
  defp youtube_id("evde-mobilite"), do: "UOc2qaogics"
  defp youtube_id("park-bank-sinav"), do: "0JUrOH--Kdk"
  defp youtube_id("park-barfiks"), do: "0_YZc2yuKkE"
  defp youtube_id("park-squat"), do: "bTmRWXbkNGQ"
  defp youtube_id("park-adim"), do: "T7PT5nVHE6s"
  defp youtube_id("salon-itis"), do: "2wFMkurVmrQ"
  defp youtube_id("salon-cekis"), do: "DOlLdf20xf0"
  defp youtube_id("salon-bacak"), do: "2q7kXFKsIwY"
  defp youtube_id("salon-core"), do: "ZBMFwWSuVK0"
  defp youtube_id(_), do: nil
end
