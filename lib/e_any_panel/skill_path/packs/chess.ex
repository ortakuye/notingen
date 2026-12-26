defmodule EAnyPanel.SkillPath.Packs.Chess do
  @moduledoc """
  Schema-only chess pack. Proves the engine is not sports-only.
  Not playable in the first ship; UI lists it as later.
  """
  @behaviour EAnyPanel.SkillPath.Pack

  def id, do: "chess"

  def spec do
    %{
      id: "chess",
      activity_slug: "satranc",
      label: "Satranç",
      playable?: false,
      profile_fields: [
        %{id: "elo", label: "ELO", type: "number", required?: true, history?: true},
        %{id: "rank", label: "Unvan / seviye", type: "text", required?: false},
        %{
          id: "weekly_hours",
          label: "Haftalık saat",
          type: "number",
          required?: true,
          history?: true
        }
      ],
      history_fields: ~w(elo weekly_hours),
      skill_axes: [
        %{id: "opening", label: "Açılış"},
        %{id: "tactics", label: "Taktik"},
        %{id: "endgame", label: "Oyun sonu"},
        %{id: "calculation", label: "Hesap"},
        %{id: "time", label: "Süre yönetimi"},
        %{id: "discipline", label: "Disiplin"}
      ],
      environments: [
        %{id: "desk", label: "Masa başı", quiet?: true, space: "small"},
        %{id: "online", label: "Online", quiet?: true, space: "small"},
        %{id: "tournament", label: "Turnuva", quiet?: false, space: "medium"}
      ],
      durations: [10, 15, 20, 30, 45],
      focus_areas: [
        %{id: "taktik", label: "Taktik", axis: "tactics"},
        %{id: "acilis", label: "Açılış", axis: "opening"}
      ],
      idols: [
        %{
          id: "magnus-carlsen",
          name: "Magnus Carlsen",
          role: "Klasik dünya şampiyonu stili",
          color: "#1f2937",
          accent: "#e5e7eb",
          initials: "MC",
          ratings: %{
            "opening" => 92,
            "tactics" => 94,
            "endgame" => 97,
            "calculation" => 96,
            "time" => 90,
            "discipline" => 93
          },
          strengths: ["endgame", "calculation"]
        }
      ],
      moves: [
        %{
          id: "catal-taktik",
          title: "Çatal taktiği",
          environment: "desk",
          environments: ~w(desk online tournament),
          axis: "tactics",
          diagram: "control",
          reps: 8,
          target: "8 pozisyon",
          steps: [
            "İki hedefi aynı anda tehdit et.",
            "Şah ve taş çatalını ayır.",
            "Cevabı hesapla."
          ],
          tip: "Sadece kendi hamleni değil, rakibin en iyi cevabını da gör.",
          youtube_id: nil,
          youtube_query: "chess fork tactic tutorial",
          home_safe?: true,
          quiet?: true,
          kind: "skill"
        }
      ],
      units: [
        %{id: "c1", title: "Ünite 1 · Taktik temel", node_ids: ["catal-taktik"]}
      ],
      weekly_challenge_ids: ["catal-taktik"]
    }
  end
end
