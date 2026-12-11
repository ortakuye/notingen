defmodule EAnyPanel.Content.Blocks.Password do
  use EAnyPanel.Content.BlockType,
    type: "password",
    label: "Şifre",
    shareable?: false

  def default_attrs, do: %{"title" => "", "personal_password_id" => nil, "device_only" => false}

  def to_markdown(%{attrs: attrs}) do
    title = Map.get(attrs || %{}, "title", "Şifre")
    "🔒 #{title} _(paylaşılamaz)_"
  end
end
