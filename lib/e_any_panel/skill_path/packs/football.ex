defmodule EAnyPanel.SkillPath.Packs.Football do
  @moduledoc "First playable Gelişim Yolu pack: youth-safe football skills."
  @behaviour EAnyPanel.SkillPath.Pack

  def id, do: "football"

  def spec do
    %{
      id: "football",
      label: "Futbol",
      playable?: true,
      profile_fields: profile_fields(),
      history_fields: ~w(height_cm weight_kg weekly_hours),
      skill_axes: skill_axes(),
      environments: environments(),
      durations: [10, 15, 20, 30, 45],
      focus_areas: focus_areas(),
      idols: idols(),
      moves: moves(),
      units: units(),
      weekly_challenge_ids: ~w(trivela makas duvar-pasi ilk-dokunus)
    }
  end

  defp profile_fields do
    [
      %{id: "birth_year", label: "Doğum yılı", type: "number", required?: true},
      %{id: "height_cm", label: "Boy (cm)", type: "number", required?: true, history?: true},
      %{id: "weight_kg", label: "Kilo (kg)", type: "number", required?: true, history?: true},
      %{
        id: "position",
        label: "Mevki",
        type: "select",
        required?: true,
        options: [
          {"Kaleci", "kaleci"},
          {"Defans", "defans"},
          {"Orta saha", "orta-saha"},
          {"Kanat", "kanat"},
          {"Forvet", "forvet"}
        ]
      },
      %{
        id: "dominant_foot",
        label: "Güçlü ayak",
        type: "select",
        required?: true,
        options: [{"Sağ", "sag"}, {"Sol", "sol"}, {"İkisi", "iki"}]
      },
      %{
        id: "weekly_hours_club",
        label: "Kulüp saati / hafta",
        type: "number",
        required?: true
      },
      %{
        id: "weekly_hours_individual",
        label: "Bireysel saat / hafta",
        type: "number",
        required?: true
      },
      %{id: "weekly_hours", label: "Toplam saat / hafta", type: "hidden", history?: true},
      %{id: "club_school", label: "Kulüp / okul", type: "text", required?: false},
      %{id: "short_goal", label: "Kısa hedef", type: "text", required?: false}
    ]
  end

  defp skill_axes do
    [
      %{id: "pace", label: "Hız"},
      %{id: "shooting", label: "Şut"},
      %{id: "passing", label: "Pas"},
      %{id: "dribbling", label: "Top Sürme"},
      %{id: "physical", label: "Fizik"},
      %{id: "vision", label: "Oyun Zekâsı / Disiplin"}
    ]
  end

  defp environments do
    [
      %{id: "home", label: "Evde", quiet?: true, space: "small"},
      %{id: "street", label: "Sokakta / Parkta", quiet?: false, space: "medium"},
      %{id: "club", label: "Kulüpte / Sahada", quiet?: false, space: "large"}
    ]
  end

  defp focus_areas do
    [
      %{id: "pas", label: "Pas", axis: "passing"},
      %{id: "sut", label: "Şut", axis: "shooting"},
      %{id: "top-surme", label: "Top sürme", axis: "dribbling"},
      %{id: "kondisyon", label: "Kondisyon", axis: "physical"},
      %{id: "mac", label: "Maç", axis: "vision"},
      %{id: "esneme", label: "Esneme", axis: "physical"}
    ]
  end

  defp idols do
    [
      idol("arda-guler", "Arda Güler", "Kanat / 10 numara", "#1d4e89", "#f4d35e", %{
        "pace" => 78,
        "shooting" => 80,
        "passing" => 88,
        "dribbling" => 90,
        "physical" => 70,
        "vision" => 89
      }),
      idol("lionel-messi", "Lionel Messi", "Oyun kurucu forvet", "#6c1d45", "#f2c14e", %{
        "pace" => 82,
        "shooting" => 92,
        "passing" => 94,
        "dribbling" => 97,
        "physical" => 68,
        "vision" => 96
      }),
      idol("kylian-mbappe", "Kylian Mbappé", "Hızlı forvet", "#0b3d91", "#e8e8e8", %{
        "pace" => 97,
        "shooting" => 90,
        "passing" => 80,
        "dribbling" => 92,
        "physical" => 78,
        "vision" => 82
      }),
      idol("erling-haaland", "Erling Haaland", "Bitirici forvet", "#6cabdd", "#1c2c5b", %{
        "pace" => 89,
        "shooting" => 94,
        "passing" => 70,
        "dribbling" => 80,
        "physical" => 93,
        "vision" => 76
      }),
      idol("jude-bellingham", "Jude Bellingham", "Merkez orta saha", "#f0c419", "#111111", %{
        "pace" => 80,
        "shooting" => 84,
        "passing" => 86,
        "dribbling" => 85,
        "physical" => 86,
        "vision" => 88
      }),
      idol("cristiano-ronaldo", "Cristiano Ronaldo", "Bitirici / kanat", "#c8102e", "#f5f5f5", %{
        "pace" => 84,
        "shooting" => 95,
        "passing" => 82,
        "dribbling" => 86,
        "physical" => 88,
        "vision" => 83
      }),
      idol("vinicius-jr", "Vinícius Jr.", "Sol kanat", "#f5c518", "#00529f", %{
        "pace" => 95,
        "shooting" => 84,
        "passing" => 78,
        "dribbling" => 93,
        "physical" => 74,
        "vision" => 80
      }),
      idol("pedri", "Pedri", "Merkez orta saha", "#a50044", "#004d98", %{
        "pace" => 76,
        "shooting" => 74,
        "passing" => 91,
        "dribbling" => 88,
        "physical" => 70,
        "vision" => 92
      })
    ]
  end

  defp idol(id, name, role, color, accent, ratings) do
    %{
      id: id,
      name: name,
      role: role,
      color: color,
      accent: accent,
      initials: initials(name),
      ratings: ratings,
      strengths: strengths(ratings)
    }
  end

  defp initials(name) do
    name
    |> String.split()
    |> Enum.map(&String.first/1)
    |> Enum.take(2)
    |> Enum.join()
  end

  defp strengths(ratings) do
    ratings
    |> Enum.sort_by(fn {_k, v} -> -v end)
    |> Enum.take(2)
    |> Enum.map(&elem(&1, 0))
  end

  defp units do
    [
      %{
        id: "u1",
        title: "Ünite 1 · Temel Kontrol ve İlk Dokunuş",
        node_ids: ~w(ilk-dokunus top-sektirme taban-cekme ic-ayak-kontrol dis-ayak-kontrol)
      },
      %{
        id: "u2",
        title: "Ünite 2 · Pas ve Zayıf Ayak",
        node_ids: ~w(duvar-pasi kisa-pas uzun-pas zayif-ayak-kontrol zayif-ayak-pas)
      },
      %{
        id: "u3",
        title: "Ünite 3 · Çalım ve Yaratıcılık",
        node_ids: ~w(makas elastico cruyff v-hareketi cift-makas vucut-calimi)
      },
      %{
        id: "u4",
        title: "Ünite 4 · Bitiricilik ve Özel Vuruşlar",
        node_ids: ~w(sut-teknigi trivela plase kafa-vurusu vole)
      },
      %{
        id: "u5",
        title: "Ünite 5 · Kondisyon, Çeviklik ve Maç Zekâsı",
        node_ids:
          ~w(ceviklik-merdiven yon-degistirme sprint-10m denge esneme mac-tarama koordinasyon)
      }
    ]
  end

  defp moves do
    [
      move(
        "ilk-dokunus",
        "İlk dokunuş",
        "home",
        "passing",
        "control",
        20,
        "20 tekrar",
        [
          "Topu yumuşak karşıla.",
          "İlk dokunuşla topu bir adım öne al.",
          "Başını kaldır, sonraki pasa bak."
        ],
        "Topa sert basma; ayak bileğin gevşek olsun.",
        "first touch football tutorial"
      ),
      move(
        "top-sektirme",
        "Top sektirme",
        "home",
        "dribbling",
        "juggle",
        30,
        "30 saniye",
        ["Topu elinle bırak.", "Ayak üstü ile yumuşak vur.", "Ritmi bozmadan say."],
        "Ayak parmağıyla değil, bağcık bölgesiyle vur.",
        "soccer juggling tutorial beginner"
      ),
      move(
        "taban-cekme",
        "Taban çekme",
        "home",
        "dribbling",
        "sole",
        16,
        "16 tekrar",
        ["Tabanınla topu geri çek.", "Diğer ayağa aktar.", "Küçük alanda yavaş tempo tut."],
        "Topu ayağının altına kilitleme; her çekişte yön değiştir.",
        "sole roll football tutorial"
      ),
      move(
        "ic-ayak-kontrol",
        "İç ayak kontrol",
        "street",
        "passing",
        "inside",
        20,
        "20 tekrar",
        ["İç ayakla topu karşıla.", "Topu vücut önünde tut.", "Hemen kısa pasa hazırlan."],
        "Ayak bileğini kilitleme; iç yüzey geniş kalsın.",
        "inside foot control soccer"
      ),
      move(
        "dis-ayak-kontrol",
        "Dış ayak kontrol",
        "street",
        "dribbling",
        "outside",
        16,
        "16 tekrar",
        ["Dış ayakla topu yana al.", "Kalçanı aç.", "İlk dokunuştan sonra hızlan."],
        "Topu çok uzağa itme; bir adımlık mesafe yeter.",
        "outside foot control soccer"
      ),
      move(
        "duvar-pasi",
        "Duvar pası",
        "street",
        "passing",
        "wall",
        24,
        "24 pas",
        [
          "Duvara iç ayakla pas ver.",
          "Dönen topu ilk dokunuşla yönlendir.",
          "Sağ ve sol ayağı değiştir."
        ],
        "Pası çok sert vurma; kontrol mesafeni koru.",
        "wall pass soccer drill"
      ),
      move(
        "kisa-pas",
        "Kısa pas",
        "club",
        "passing",
        "pass",
        20,
        "20 pas",
        [
          "Destek ayağını topun yanına koy.",
          "İç ayakla hedefe yuvarla.",
          "Pas sonrası hemen açıl."
        ],
        "Vücudun hedefe dönük olsun.",
        "short passing soccer technique"
      ),
      move(
        "uzun-pas",
        "Uzun pas",
        "club",
        "passing",
        "longpass",
        12,
        "12 pas",
        [
          "Destek ayağını biraz geride tut.",
          "Ayak üstü içi ile kaldır.",
          "Hedefin göğüs hizasına gönder."
        ],
        "Sadece güç değil, ayak açısı önemli.",
        "long pass soccer technique"
      ),
      move(
        "zayif-ayak-kontrol",
        "Zayıf ayak kontrolü",
        "home",
        "dribbling",
        "weak",
        20,
        "20 tekrar",
        [
          "Sadece zayıf ayağı kullan.",
          "Topu yavaş ve yakın tut.",
          "Her 5 tekrarda yön değiştir."
        ],
        "Güçlü ayağa kaçma; denge için kollarını aç.",
        "weak foot control soccer"
      ),
      move(
        "zayif-ayak-pas",
        "Zayıf ayak pası",
        "street",
        "passing",
        "weakpass",
        16,
        "16 pas",
        [
          "Zayıf ayak içi ile kısa pas.",
          "Hedefi küçük tut.",
          "Tempo düşük, isabet yüksek olsun."
        ],
        "Ayak ucuyla dürtme; iç yüzey kullan.",
        "weak foot passing drill"
      ),
      move(
        "makas",
        "Makas (stepover)",
        "street",
        "dribbling",
        "stepover",
        12,
        "12 tekrar",
        [
          "Topun üzerinden ayağını geçir.",
          "Diğer ayakla ters yöne çık.",
          "Omuzunu da aynı yöne yatır."
        ],
        "Makası çok yavaş yapma; çıkış adımı hızlı olsun.",
        "stepover soccer tutorial"
      ),
      move(
        "elastico",
        "Elastico",
        "street",
        "dribbling",
        "elastico",
        10,
        "10 tekrar",
        ["Dış ayakla topu dışarı göster.", "Aynı ayakla içe çek.", "Ters yöne patla."],
        "İki hareketi tek ayakta birleştir; top ayağından kopmasın.",
        "elastico soccer tutorial"
      ),
      move(
        "cruyff",
        "Cruyff dönüşü",
        "street",
        "dribbling",
        "cruyff",
        10,
        "10 tekrar",
        ["Şut gibi yaklaş.", "Ayak içiyle topu destek ayağının arkasına çek.", "Dön ve hızlan."],
        "Topu çok uzağa çekme; dönüşten sonra ilk adım uzun olsun.",
        "cruyff turn tutorial"
      ),
      move(
        "v-hareketi",
        "V hareketi",
        "home",
        "dribbling",
        "vmove",
        16,
        "16 tekrar",
        ["Tabanla topu geri çek.", "Dış ayakla V çizerek çık.", "Küçük alanda sessiz çalış."],
        "Evde zıplama; kayarak yön değiştir.",
        "v move soccer tutorial"
      ),
      move(
        "cift-makas",
        "Çift makas",
        "street",
        "dribbling",
        "stepover",
        8,
        "8 tekrar",
        ["Sağ makas yap.", "Hemen sol makas ekle.", "İkinci makastan sonra çık."],
        "İkinci makasta dengeyi kaybetme.",
        "double stepover tutorial"
      ),
      move(
        "vucut-calimi",
        "Vücut çalımı",
        "street",
        "dribbling",
        "feint",
        12,
        "12 tekrar",
        ["Omuzunu bir yöne yatır.", "Kalçanı ters yöne aç.", "Topu diğer ayakla al."],
        "Sadece ayak değil, omuz da yalan söylesin.",
        "body feint soccer tutorial"
      ),
      move(
        "sut-teknigi",
        "Şut tekniği",
        "club",
        "shooting",
        "shot",
        12,
        "12 şut",
        [
          "Destek ayağını topun yanına koy.",
          "Ayak üstü ile merkeze vur.",
          "Vuruş sonrası ayağını hedefe uzat."
        ],
        "Geriye yaslanma; göğsün topun üstünde kalsın.",
        "soccer shooting technique beginner"
      ),
      move(
        "trivela",
        "Trivela",
        "club",
        "shooting",
        "trivela",
        10,
        "10 vuruş",
        [
          "Topun dışına yaklaş.",
          "Ayak dışıyla topun dış yanına sürt.",
          "Vuruş sonrası yana açıl, falso ver."
        ],
        "Ayak ucuyla dürtme; dış yüzey fırça gibi geçsin.",
        "trivela shot tutorial",
        "0jrcJv1xhvE"
      ),
      move(
        "plase",
        "Plase",
        "club",
        "shooting",
        "placed",
        10,
        "10 plase",
        ["İç ayakla köşeyi seç.", "Sertlik yerine yerleştir.", "Kaleci tarafının tersine bak."],
        "Çok yukarı kaldırma; yerden veya diz hizasından git.",
        "placed shot soccer tutorial"
      ),
      move(
        "kafa-vurusu",
        "Kafa vuruşu",
        "club",
        "shooting",
        "header",
        8,
        "8 kafa",
        ["Topa alınla vur.", "Gözlerin açık kalsın.", "Boyun değil, belden güç al."],
        "Gözlerini kapatma; tepeyle değil alınla vur. Küçük yaşta hafif top kullan.",
        "soccer heading technique youth"
      ),
      move(
        "vole",
        "Vole",
        "club",
        "shooting",
        "volley",
        8,
        "8 vole",
        [
          "Top düşerken yan dur.",
          "Ayak üstü ile zamanla.",
          "Vuruş anında ayak bileğini kilitle."
        ],
        "Topu çok yüksekte karşılama; diz hizası daha güvenli.",
        "soccer volley technique"
      ),
      move(
        "ceviklik-merdiven",
        "Çeviklik merdiveni",
        "street",
        "physical",
        "ladder",
        6,
        "6 tur",
        ["Küçük adımlarla ilerle.", "Ayakların çizgiye değmesin.", "Kollarını ritme kat."],
        "Hızdan önce doğru adım. Evde hayali kareler yeter.",
        "agility ladder soccer youth"
      ),
      move(
        "yon-degistirme",
        "Yön değiştirme",
        "street",
        "pace",
        "cut",
        10,
        "10 kesiş",
        ["Kısa sprint at.", "Dizini kırarak yön değiştir.", "İlk adımda tekrar hızlan."],
        "Dik dönüş yapma; adımını küçült.",
        "change of direction drill youth"
      ),
      move(
        "sprint-10m",
        "10 metre sprint",
        "club",
        "pace",
        "sprint",
        6,
        "6 çıkış",
        ["Alçak çıkış al.", "İlk 5 adımı güçlü bas.", "Bit çizgisini geç."],
        "Nefesini tutma; 10 yaş için mesafe kısa kalsın.",
        "10m sprint drill youth soccer"
      ),
      move(
        "denge",
        "Denge",
        "home",
        "physical",
        "balance",
        4,
        "4 x 20 sn",
        [
          "Tek ayak üstünde dur.",
          "Topu diğer ayakla hafifçe tut.",
          "Gözünü bir noktaya sabitle."
        ],
        "Sallanırsan süreyi baştan başlatma; toparlanıp devam et.",
        "balance drill youth soccer"
      ),
      move(
        "esneme",
        "Esneme",
        "home",
        "physical",
        "stretch",
        6,
        "6 hareket",
        [
          "Baldır, arka bacak ve kalça esnet.",
          "Her pozisyonda 20 saniye kal.",
          "Nefesini bırakarak uzat."
        ],
        "Yaylanma; yavaş ve kontrollü esne.",
        "youth soccer stretching routine"
      ),
      move(
        "mac-tarama",
        "Maç taraması",
        "club",
        "vision",
        "scan",
        12,
        "12 tarama",
        ["Top gelmeden omzunun üstünden bak.", "Boş alanı seç.", "İlk dokunuşu o yöne al."],
        "Sadece topa bakma; başını iki yana çevir.",
        "scanning drill soccer"
      ),
      move(
        "koordinasyon",
        "Koordinasyon",
        "home",
        "physical",
        "coord",
        8,
        "8 tur",
        ["Ayak değiştirerek küçük adım.", "Kolları çapraz kullan.", "Sessiz ve yerinde çalış."],
        "Evde zıplama; komşuyu rahatsız etme.",
        "coordination drill kids soccer"
      )
    ]
  end

  defp move(id, title, env, axis, diagram, reps, target, steps, tip, query, yt \\ nil) do
    home_safe? =
      env == "home" or diagram in ~w(control juggle sole vmove weak stretch balance coord)

    %{
      id: id,
      title: title,
      environment: env,
      environments: move_envs(env, home_safe?),
      axis: axis,
      diagram: diagram,
      reps: reps,
      target: target,
      steps: steps,
      tip: tip,
      youtube_id: yt,
      youtube_query: query,
      home_safe?: home_safe?,
      quiet?: home_safe?,
      kind: move_kind(axis)
    }
  end

  defp move_envs("home", _), do: ~w(home street club)
  defp move_envs("street", true), do: ~w(home street club)
  defp move_envs("street", false), do: ~w(street club)
  defp move_envs("club", true), do: ~w(home street club)
  defp move_envs("club", false), do: ~w(street club)
  defp move_envs(_, _), do: ~w(street club)

  defp move_kind(axis) when axis in ~w(physical pace), do: "condition"
  defp move_kind("vision"), do: "mind"
  defp move_kind(_), do: "skill"
end
