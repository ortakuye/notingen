defmodule EAnyPanel.Blog.Dns do
  @moduledoc "Read-only DNS lookups for custom blog domains. Never writes DNS."

  def txt(name) when is_binary(name) do
    lookup(name, :txt)
    |> Enum.map(&txt_value/1)
    |> Enum.reject(&(&1 == ""))
  end

  def cname(name) when is_binary(name) do
    case lookup(name, :cname) do
      [value | _] -> value |> to_string() |> String.trim_trailing(".") |> String.downcase()
      _ -> nil
    end
  end

  def resolves?(name) when is_binary(name) do
    lookup(name, :a) != [] or lookup(name, :aaaa) != [] or not is_nil(cname(name))
  end

  defp lookup(name, type) do
    case Application.get_env(:e_any_panel, :blog_dns_lookup) do
      fun when is_function(fun, 2) ->
        fun.(name, type)

      _ ->
        name
        |> String.to_charlist()
        |> :inet_res.lookup(:in, type)
        |> List.wrap()
    end
  rescue
    _ -> []
  end

  defp txt_value(value) when is_list(value), do: value |> List.flatten() |> to_string()
  defp txt_value(value) when is_binary(value), do: value
  defp txt_value(value), do: to_string(value)
end
