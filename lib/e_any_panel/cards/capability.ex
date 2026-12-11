defmodule EAnyPanel.Cards.Capability do
  @moduledoc """
  Named capabilities a Card can carry. Maps onto existing BlockType modules
  where possible; AI/MCP tools address capabilities, not storage tables.
  """

  alias EAnyPanel.Content.Registry

  @catalog %{
    "note" => %{label: "Not", block_types: ["paragraph", "heading", "divider"], sensitive: false},
    "markdown" => %{label: "Markdown", block_types: ["paragraph", "heading"], sensitive: false},
    "task" => %{label: "Görev", block_types: ["todo"], sensitive: false},
    "checklist" => %{label: "Kontrol listesi", block_types: ["checklist_item"], sensitive: false},
    "bookmark" => %{label: "Yer imi", block_types: ["link"], sensitive: false},
    "password" => %{label: "Şifre", block_types: ["password"], sensitive: true},
    "price" => %{label: "Fiyat", block_types: ["price_watch"], sensitive: false},
    "file" => %{label: "Dosya", block_types: ["file", "image"], sensitive: false},
    "reminder" => %{label: "Hatırlatıcı", block_types: ["todo"], sensitive: false},
    "memory" => %{label: "AI hafızası", block_types: [], sensitive: false},
    "message" => %{label: "Mesaj", block_types: [], sensitive: false},
    "social" => %{label: "Sosyal gönderi", block_types: [], sensitive: false},
    # Reserved for Universal Human Gateway (docs/roadmap/universal-human-gateway.md).
    # No storage yet — avoids renaming Card capabilities when HAP lands.
    "human_action" => %{label: "İnsan eylemi", block_types: [], sensitive: false},
    "approval" => %{label: "Onay", block_types: [], sensitive: false},
    "authentication" => %{label: "Kimlik doğrulama", block_types: [], sensitive: true},
    "authorization" => %{label: "Yetkilendirme", block_types: [], sensitive: true},
    "decision" => %{label: "Karar", block_types: [], sensitive: false},
    "credential_request" => %{
      label: "Kimlik bilgisi talebi",
      block_types: ["password"],
      sensitive: true
    },
    "payment" => %{label: "Ödeme", block_types: [], sensitive: true},
    "signature" => %{label: "İmza", block_types: [], sensitive: true},
    "physical_action" => %{label: "Fiziksel eylem", block_types: [], sensitive: false},
    "expert_review" => %{label: "Uzman incelemesi", block_types: [], sensitive: false},
    "access_request" => %{label: "Erişim talebi", block_types: [], sensitive: true},
    "verification" => %{label: "Doğrulama", block_types: [], sensitive: false},
    "recovery" => %{label: "Kurtarma", block_types: [], sensitive: false},
    "delegation" => %{label: "Devretme", block_types: [], sensitive: false}
  }

  def list, do: Enum.map(@catalog, fn {id, meta} -> Map.put(meta, :id, id) end)

  def get(id) when is_binary(id), do: Map.get(@catalog, id)

  def get!(id) do
    case get(id) do
      nil -> raise ArgumentError, "unknown capability: #{id}"
      meta -> Map.put(meta, :id, id)
    end
  end

  def sensitive?(id), do: match?(%{sensitive: true}, get(id) || %{})

  def from_block_type(type) when is_binary(type) do
    Enum.find_value(@catalog, fn {cap, %{block_types: types}} ->
      if type in types, do: cap
    end)
  end

  def block_modules(capability_id) do
    case get(capability_id) do
      %{block_types: types} ->
        Enum.map(types, &Registry.get/1) |> Enum.reject(&is_nil/1)

      _ ->
        []
    end
  end
end
