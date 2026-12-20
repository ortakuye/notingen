defmodule EAnyPanel.Nodeingen.Merkle do
  @moduledoc "SHA-256 Merkle root over proof payload hashes. Leaves are hashes only."

  def root([]), do: hash_hex("")

  def root(hashes) when is_list(hashes) do
    hashes
    |> Enum.map(&normalize_leaf/1)
    |> reduce_level()
    |> Base.encode16(case: :lower)
  end

  defp reduce_level([only]), do: only

  defp reduce_level(level) do
    level
    |> pair_up()
    |> Enum.map(fn {a, b} -> :crypto.hash(:sha256, a <> b) end)
    |> reduce_level()
  end

  defp pair_up(list) do
    list
    |> Enum.chunk_every(2)
    |> Enum.map(fn
      [a, b] -> {a, b}
      [a] -> {a, a}
    end)
  end

  defp normalize_leaf(hex) when is_binary(hex) do
    case Base.decode16(hex, case: :mixed) do
      {:ok, bin} when byte_size(bin) == 32 -> bin
      _ -> :crypto.hash(:sha256, hex)
    end
  end

  defp hash_hex(bin), do: :crypto.hash(:sha256, bin)
end
