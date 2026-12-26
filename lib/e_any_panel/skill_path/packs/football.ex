defmodule EAnyPanel.SkillPath.Packs.Football do
  @moduledoc "First playable Gelişim Yolu pack: youth-safe football skills."
  @behaviour EAnyPanel.SkillPath.Pack

  def id, do: "football"

  def spec do
    %{
      id: "football",
      activity_slug: "futbol",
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
      weekly_challenge_ids: ~w(trivela makas duvar-pasi ilk-dokunus),
      idol_paths: idol_paths()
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

  defp idol_paths do
    [
      %{
        id: "genel",
        idol_id: nil,
        title: "Genel Futbol Yolu",
        slogan: "Beş ünite, adım adım",
        kind: "curriculum",
        steps: nil
      },
      %{
        id: "arda_guler",
        idol_id: "arda-guler",
        title: "Ben Arda Güler olacağım",
        slogan: "Sol ayak, dar alan, ilk dokunuş",
        kind: "idol",
        steps: arda_steps()
      },
      %{
        id: "cristiano_ronaldo",
        idol_id: "cristiano-ronaldo",
        title: "Ben Ronaldo olacağım",
        slogan: "Hızlı adım, şut, sıçrama",
        kind: "idol",
        steps: ronaldo_steps()
      }
    ]
  end

  defp arda_steps do
    [
      path_step(
        "arda-l1-taban",
        "taban-cekme",
        "Sol ayak tabanla top çekme",
        1,
        3,
        10,
        "3 dk · 10 tekrar",
        "Sol ayak tabanınla topu yavaşça geri çek. 10 kez yeter.",
        "Önce top dururken yavaşça 5 kez dene."
      ),
      path_step(
        "arda-l2-sol-kontrol",
        "zayif-ayak-kontrol",
        "Sol ayak kontrolü",
        2,
        4,
        10,
        "4 dk · 10 tekrar",
        "Sadece sol ayak. Topu yakın tut, acele etme.",
        "Önce sol ayakla topu 5 kez durdur, sonra devam et."
      ),
      path_step(
        "arda-l3-ilk-dokunus",
        "ilk-dokunus",
        "Dar alan ilk dokunuş",
        3,
        4,
        10,
        "4 dk · 10 tekrar",
        "İlk dokunuşla topu bir adım öne al. Dar alan yeter.",
        "Önce duran topa yumuşak 5 dokunuş yap."
      ),
      path_step(
        "arda-l4-v",
        "v-hareketi",
        "Dar alanda V hareketi",
        4,
        4,
        8,
        "4 dk · 8 tekrar",
        "Tabanla çek, dış ayakla V çiz. Evde sessiz çalış.",
        "Önce sadece taban çekmeyi 5 kez tekrarla."
      ),
      path_step(
        "arda-l5-vucut",
        "vucut-calimi",
        "Vücut çalımı",
        5,
        5,
        8,
        "5 dk · 8 tekrar",
        "Omuz bir yöne, kalça ters yöne. Top diğer ayakta kalsın.",
        "Önce topsuz 5 kez omuz yatır, sonra topla dene."
      ),
      path_step(
        "arda-l6-ara-pas",
        "kisa-pas",
        "Ara pas",
        6,
        5,
        10,
        "5 dk · 10 pas",
        "İç ayakla kısa ara pas. Hedef küçük olsun.",
        "Önce 5 yavaş iç ayak pası, tempo sonra gelsin."
      ),
      path_step(
        "arda-l7-trivela",
        "trivela",
        "Trivela",
        7,
        5,
        8,
        "5 dk · 8 vuruş",
        "Ayak dışıyla topun dış yanına sürt. Falso sonra gelir.",
        "Önce dış ayakla 5 yavaş dokunuş, vuruş sonra."
      ),
      path_step(
        "arda-l8-duran-top",
        "plase",
        "Duran top",
        8,
        5,
        8,
        "5 dk · 8 plase",
        "Duran topa iç ayakla köşeyi seç. Yerleştir, kaldırma.",
        "Önce duran topa 5 yavaş iç ayak vuruşu yap."
      )
    ]
  end

  defp ronaldo_steps do
    [
      path_step(
        "ronaldo-l1-makas",
        "makas",
        "Durarak tek sahte adım (step-over)",
        1,
        3,
        10,
        "3 dk · 10 tekrar",
        "Dur, topun üzerinden bir sahte adım at. 10 kez yeter.",
        "Önce topsuz 5 sahte adım, sonra topu koy."
      ),
      path_step(
        "ronaldo-l2-cift-makas",
        "cift-makas",
        "Çift sahte adım",
        2,
        4,
        8,
        "4 dk · 8 tekrar",
        "Sağ makas, hemen sol makas. İkinci adımdan sonra çık.",
        "Önce tek makası 5 kez yavaşça tekrarla."
      ),
      path_step(
        "ronaldo-l3-yon",
        "yon-degistirme",
        "Patlayıcı yön değiştirme",
        3,
        4,
        8,
        "4 dk · 8 kesiş",
        "Kısa koş, dizini kır, ilk adımda tekrar hızlan.",
        "Önce yürüyerek 5 kez yön değiştir."
      ),
      path_step(
        "ronaldo-l4-hiz",
        "sprint-10m",
        "Hızlı adım",
        4,
        4,
        6,
        "4 dk · 6 çıkış",
        "Kısa mesafe. İlk 5 adımı güçlü bas.",
        "Önce 5 hızlı ama kısa adım, sprint sonra."
      ),
      path_step(
        "ronaldo-l5-sut",
        "sut-teknigi",
        "Çift ayak şut · sağ",
        5,
        5,
        8,
        "5 dk · 8 şut",
        "Destek ayağı topun yanında. Merkeze vur, acele etme.",
        "Önce duran topa 5 yavaş şut dene."
      ),
      path_step(
        "ronaldo-l6-sol-sut",
        "zayif-ayak-pas",
        "Çift ayak şut · sol",
        6,
        5,
        8,
        "5 dk · 8 vuruş",
        "Sol ayak içi veya üstü. İsabet, güçten önce gelir.",
        "Önce sol ayakla 5 yavaş pas, şut sonra."
      ),
      path_step(
        "ronaldo-l7-kafa",
        "kafa-vurusu",
        "Sıçrama ve kafa",
        7,
        5,
        6,
        "5 dk · 6 kafa",
        "Hafif top. Alınla vur, gözlerin açık kalsın.",
        "Önce topsuz 5 küçük sıçrama, kafa sonra."
      ),
      path_step(
        "ronaldo-l8-frikik",
        "plase",
        "Serbest vuruş",
        8,
        5,
        8,
        "5 dk · 8 vuruş",
        "Duran top. Köşeyi seç, yerleştir.",
        "Önce duran topa 5 yavaş plase dene."
      )
    ]
  end

  defp path_step(id, move_id, title, level, minutes, reps, target, tip, easier) do
    %{
      id: id,
      move_id: move_id,
      title: title,
      level: level,
      minutes: minutes,
      reps: reps,
      target: target,
      tip: tip,
      easier: easier
    }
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
