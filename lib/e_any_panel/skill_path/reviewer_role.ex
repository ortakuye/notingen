defmodule EAnyPanel.SkillPath.ReviewerRole do
  @moduledoc """
  Lightweight reviewer labels for drill submissions. No permission matrix:
  the athlete or chosen reviewer picks a role with one tap.
  """

  @roles ~w(antrenor veli ogretmen kaptan arkadas ai)

  @labels %{
    "antrenor" => "Antrenör",
    "veli" => "Veli",
    "ogretmen" => "Öğretmen",
    "kaptan" => "Kaptan",
    "arkadas" => "Arkadaş",
    "ai" => "AI"
  }

  @aliases %{
    "antrenor" => "antrenor",
    "antrenör" => "antrenor",
    "coach" => "antrenor",
    "koc" => "antrenor",
    "koç" => "antrenor",
    "veli" => "veli",
    "parent" => "veli",
    "ebeveyn" => "veli",
    "ogretmen" => "ogretmen",
    "öğretmen" => "ogretmen",
    "teacher" => "ogretmen",
    "kaptan" => "kaptan",
    "captain" => "kaptan",
    "arkadas" => "arkadas",
    "arkadaş" => "arkadas",
    "friend" => "arkadas",
    "ai" => "ai"
  }

  def roles, do: @roles

  def human_roles, do: Enum.reject(@roles, &(&1 == "ai"))

  def normalize(role) when is_binary(role) do
    key = role |> String.trim() |> String.downcase()
    Map.get(@aliases, key)
  end

  def normalize(_), do: nil

  def label(role) do
    Map.get(@labels, normalize(role) || role, "İnceleyici")
  end

  def badge(role) do
    "#{label(role)} Onaylı"
  end

  def kind("ai"), do: "ai"
  def kind(role) when is_binary(role), do: if(normalize(role) == "ai", do: "ai", else: "human")
  def kind(_), do: "human"

  def choices do
    Enum.map(human_roles(), fn role -> {label(role), role} end)
  end
end
