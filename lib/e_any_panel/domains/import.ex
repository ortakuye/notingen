defmodule EAnyPanel.Domains.Import do
  @moduledoc """
  CSV / simple XLSX preview. Secrets columns are ignored.
  """

  @secret_keys ~w(password parola secret token api_key private_key totp 2fa)

  def preview(user_id, filename, binary) when is_binary(binary) do
    with {:ok, rows} <- parse(filename, binary) do
      existing =
        EAnyPanel.Domains.list(user_id)
        |> Enum.map(& &1.name)
        |> MapSet.new()

      preview =
        Enum.map(rows, fn row ->
          name = row["domain"] || row["name"] || row["alan"] || ""
          name = name |> String.trim() |> String.downcase()

          %{
            name: name,
            registrar: row["registrar"] || row["firma"],
            expires_on: row["expires_on"] || row["bitis"] || row["bitiş"],
            dns_provider: row["dns"] || row["dns_provider"],
            hosting_provider: row["hosting"] || row["hosting_provider"],
            status: row["status"] || row["durum"] || "active",
            duplicate?: MapSet.member?(existing, name),
            valid?: EAnyPanel.Domains.Probe.hostname?(name)
          }
        end)

      {:ok, preview}
    end
  end

  def parse(filename, binary) do
    name = filename |> to_string() |> String.downcase()

    cond do
      String.ends_with?(name, ".xlsx") -> parse_xlsx(binary)
      true -> parse_csv(binary)
    end
  end

  def parse_csv(text) when is_binary(text) do
    lines =
      text
      |> String.replace("\r\n", "\n")
      |> String.split("\n", trim: true)

    case lines do
      [] ->
        {:ok, []}

      [header | rest] ->
        keys = header |> split_csv() |> Enum.map(&normalize_key/1)

        rows =
          Enum.map(rest, fn line ->
            values = split_csv(line)

            keys
            |> Enum.zip(values)
            |> Map.new()
            |> drop_secrets()
          end)

        {:ok, rows}
    end
  end

  defp parse_xlsx(binary) do
    case :zip.unzip(binary, [:memory]) do
      {:ok, files} ->
        files = Map.new(files, fn {name, data} -> {to_string(name), data} end)
        shared = parse_shared(files["xl/sharedStrings.xml"])
        sheet = files["xl/worksheets/sheet1.xml"]

        if is_binary(sheet) do
          {:ok, sheet_rows(sheet, shared)}
        else
          {:error, :no_sheet}
        end

      {:error, _} ->
        {:error, :bad_xlsx}
    end
  end

  defp parse_shared(nil), do: []

  defp parse_shared(xml) do
    Regex.scan(~r/<t[^>]*>([^<]*)<\/t>/, xml)
    |> Enum.map(fn [_, text] -> unescape(text) end)
  end

  defp sheet_rows(xml, shared) do
    Regex.scan(~r/<row[^>]*>(.*?)<\/row>/s, xml)
    |> Enum.map(fn [_, row] ->
      Regex.scan(~r/<c([^>]*)>(?:.*?<v>([^<]*)<\/v>)?/s, row)
      |> Enum.map(fn
        [_, attrs, value] -> cell_value(attrs, value, shared)
        [_, attrs] -> cell_value(attrs, "", shared)
      end)
    end)
    |> rows_to_maps()
  end

  defp cell_value(attrs, value, shared) do
    if String.contains?(attrs, "t=\"s\"") do
      idx = String.to_integer(value || "0")
      Enum.at(shared, idx) || ""
    else
      value || ""
    end
  rescue
    _ -> value || ""
  end

  defp rows_to_maps([]), do: []

  defp rows_to_maps([header | rest]) do
    keys = Enum.map(header, &normalize_key/1)

    Enum.map(rest, fn values ->
      keys
      |> Enum.zip(values)
      |> Map.new()
      |> drop_secrets()
    end)
  end

  defp drop_secrets(row) do
    Map.drop(row, @secret_keys)
  end

  defp normalize_key(key) do
    key
    |> to_string()
    |> String.trim()
    |> String.downcase()
    |> String.replace(" ", "_")
  end

  defp split_csv(line) do
    line
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.trim(&1, "\""))
  end

  defp unescape(text) do
    text
    |> String.replace("&amp;", "&")
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
  end
end
