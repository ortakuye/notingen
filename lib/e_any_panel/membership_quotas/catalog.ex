defmodule EAnyPanel.MembershipQuotas.Catalog do
  @moduledoc """
  Official membership-quota facts. Developer API billing is listed only as a
  non-source so the UI can keep the two meters apart.
  """

  @providers [
    %{
      id: "cursor",
      label: "Cursor",
      official_check: "Cursor / Grok panosu: Usage veya Billing",
      official_url: "https://cursor.com/dashboard",
      auto?: false,
      auto_reason:
        "Kişisel üyelikte kalan kota için resmi genel API veya MCP yok. Admin API takım harcamasıdır; Cloud Agents kullanımı ajan koşusudur. İkisi de üyelik kotası değildir.",
      windows: [
        %{key: "included", label: "Dahil kullanım", kind: "included"},
        %{key: "prepaid_credit", label: "Ön ödemeli kredi (dahil kota değil)", kind: "credit"}
      ]
    },
    %{
      id: "chatgpt",
      label: "ChatGPT",
      official_check: "ChatGPT Ayarlar → Kullanım",
      official_url: "https://chatgpt.com/",
      auto?: false,
      auto_reason:
        "Kalan üyelik kotası için resmi genel API yok. OpenAI Platform API hız limiti ve API kredisi ayrı geliştirici faturasıdır; ChatGPT üyeliği değildir.",
      windows: [
        %{key: "five_hour", label: "5 saatlik dahil kullanım", kind: "included"},
        %{key: "weekly", label: "Haftalık dahil kullanım", kind: "included"},
        %{key: "credits", label: "Kişisel kredi (dahil kota değil)", kind: "credit"}
      ]
    },
    %{
      id: "antigravity",
      label: "Google Antigravity",
      official_check: "Antigravity Ayarlar veya agy usage",
      official_url: "https://antigravity.google/docs/cli/commands/usage/",
      auto?: true,
      auto_reason:
        "Üçüncü taraf uygulamalar için genel kota API'si yok. Resmi yol, bu makinede oturum açmış Antigravity CLI (`agy usage --json`) ise çalışır. Gemini API anahtarı üyelik kotası vermez.",
      windows: [
        %{key: "gemini_weekly", label: "Gemini haftalık", kind: "included"},
        %{key: "gemini_5h", label: "Gemini 5 saat", kind: "included"},
        %{key: "partner_weekly", label: "Claude / GPT haftalık", kind: "included"},
        %{key: "partner_5h", label: "Claude / GPT 5 saat", kind: "included"}
      ]
    }
  ]

  def providers, do: @providers

  def provider(id) when is_binary(id), do: Enum.find(@providers, &(&1.id == id))
  def provider(_), do: nil

  def known?(id) when is_binary(id), do: Enum.any?(@providers, &(&1.id == id))
  def known?(_), do: false

  def window(provider_id, window_key) do
    case provider(provider_id) do
      %{windows: windows} -> Enum.find(windows, &(&1.key == window_key))
      _ -> nil
    end
  end
end
