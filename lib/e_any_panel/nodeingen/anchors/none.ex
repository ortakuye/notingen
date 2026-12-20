defmodule EAnyPanel.Nodeingen.Anchors.None do
  @behaviour EAnyPanel.Nodeingen.Anchor

  def id, do: "none"

  def anchor(root_hash, _opts) when is_binary(root_hash) do
    {:ok, %{"adapter" => "none", "root_hash" => root_hash, "local" => true}}
  end
end
