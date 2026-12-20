defmodule EAnyPanel.Nodeingen.Canonical do
  @moduledoc """
  Deterministic JSON + SHA-256. Proofs hash canonical payloads only; note
  bodies and secrets never enter the signed document.
  """

  def encode(term) do
    term
    |> normalize()
    |> Jason.encode!()
  end

  def hash(term) do
    :crypto.hash(:sha256, encode(term)) |> Base.encode16(case: :lower)
  end

  def hash_bytes(bin) when is_binary(bin) do
    :crypto.hash(:sha256, bin) |> Base.encode16(case: :lower)
  end

  defp normalize(%_{} = struct), do: struct |> Map.from_struct() |> normalize()

  defp normalize(map) when is_map(map) do
    map
    |> Enum.map(fn {k, v} -> {to_string(k), normalize(v)} end)
    |> Enum.sort_by(&elem(&1, 0))
    |> Jason.OrderedObject.new()
  end

  defp normalize(list) when is_list(list), do: Enum.map(list, &normalize/1)
  defp normalize(other), do: other
end
