defmodule EAnyPanel.Hub.NotingenBridge do
  @moduledoc """
  Bridges laptop/OneNote NOTINGEN mapping into hub activities.

  OneNote daily pages remain the notebook originals. This module only reads,
  parses activity rows, and proposes hub inserts. Conflicts are returned to the
  caller; nothing is silently overwritten.
  """

  import Ecto.Query
  alias EAnyPanel.{Hub, HubEntry, Repo}
  alias EAnyPanel.Integrations.OneNote

  @record_id ~r/\b([A-Z]{2,5}-\d{8}-\d{3})\b/

  @doc "Static customer map aligned with SAP/NOTINGEN-ESLEME.json."
  def customers do
    [
      %{
        name: "Köksan",
        page_id:
          "0-a3dbaaadac1f4ae098cd1c8b277d47b2!81-545AE3464369E1A8!s22dc01616efe49acbe610e66bfa32474",
        section_id: "0-545AE3464369E1A8!s22dc01616efe49acbe610e66bfa32474",
        onenote_web_url:
          "https://onedrive.live.com/redir.aspx?cid=545ae3464369e1a8&page=edit&resid=545AE3464369E1A8!s6882c7d9d4944a7fb8a5a6970ebd4a3a&parId=545AE3464369E1A8!107&wd=target%2810%20K%C3%B6ksan.one%7C53b38c96-324d-41a8-be30-71f57084f59d%2F2026-12%20%5C%7C%20G%C3%BCnl%C3%BCk%20Aktivite%7Ce190f5d7-f194-48a9-b515-0dcce18d19cd%2F%29",
        markdown_hint: "SAP/Müşteriler/Köksan/NOTINGEN-DURUM.md"
      },
      %{
        name: "Gratis",
        page_id:
          "0-42a3d23f1d9f4bff84fd7f4c10ed4ef1!48-545AE3464369E1A8!s714969232ddc4e68bce5e19be7eedacf",
        section_id: "0-545AE3464369E1A8!s714969232ddc4e68bce5e19be7eedacf",
        onenote_web_url:
          "https://onedrive.live.com/redir.aspx?cid=545ae3464369e1a8&page=edit&resid=545AE3464369E1A8!s6882c7d9d4944a7fb8a5a6970ebd4a3a&parId=545AE3464369E1A8!107&wd=target%2811%20Gratis.one%7C7584b4c8-3534-4238-9fe8-9f17c661c078%2F2026-12%20%5C%7C%20G%C3%BCnl%C3%BCk%20Aktivite%7Cad17ae3f-8253-48d0-b0b6-8d78b3469329%2F%29",
        markdown_hint: "SAP/Müşteriler/Gratis/NOTINGEN-DURUM.md"
      },
      %{
        name: "Mata",
        page_id:
          "0-2033d36f2e014cc3b6ba70516265bd82!32-545AE3464369E1A8!s6663908661034987b685bb1bd1b036ef",
        section_id: "0-545AE3464369E1A8!s6663908661034987b685bb1bd1b036ef",
        onenote_web_url:
          "https://onedrive.live.com/redir.aspx?cid=545ae3464369e1a8&page=edit&resid=545AE3464369E1A8!s6882c7d9d4944a7fb8a5a6970ebd4a3a&parId=545AE3464369E1A8!107&wd=target%2812%20Mata.one%7C1013ea39-6915-4b67-8f10-10fdf66f57b4%2F2026-12%20%5C%7C%20G%C3%BCnl%C3%BCk%20Aktivite%7Ccd8db1ae-9957-4fe6-8fef-3a5156ff6915%2F%29",
        markdown_hint: "SAP/Müşteriler/Mata/NOTINGEN-DURUM.md"
      }
    ]
  end

  def customer(name) when is_binary(name),
    do: Enum.find(customers(), &(String.downcase(&1.name) == String.downcase(name)))

  @doc "Parse NOTINGEN-DURUM.md activity table rows into activity attrs."
  def parse_durum_markdown(markdown, customer) when is_binary(markdown) and is_binary(customer) do
    markdown
    |> String.split(~r/\r?\n/)
    |> Enum.map(&parse_table_row(&1, customer))
    |> Enum.reject(&is_nil/1)
  end

  @doc "Extract activity-like rows from OneNote HTML using record IDs and nearby text."
  def parse_onenote_html(html, customer) when is_binary(html) and is_binary(customer) do
    text = OneNote.html_preview(html, 20_000)

    case Regex.scan(@record_id, text) do
      [] ->
        parse_durum_markdown(text, customer)

      matches ->
        ids = matches |> Enum.map(&hd/1) |> Enum.uniq()

        Enum.map(ids, fn id ->
          snippet = extract_snippet(text, id)

          %{
            "kind" => "activity",
            "external_id" => id,
            "title" => title_from_snippet(id, snippet),
            "category" => customer,
            "work_date" => date_from_record_id(id),
            "minutes" => minutes_from_snippet(snippet),
            "status" => "open",
            "body" => snippet,
            "url" => nil
          }
        end)
    end
  end

  @doc """
  Reconcile incoming activity attrs with the owner's hub.

  Returns %{created: [...], skipped_same: [...], conflicts: [%{existing, incoming}]}.
  Does not write conflicts.
  """
  def reconcile(user_id, rows) when is_list(rows) do
    Enum.reduce(rows, %{created: [], skipped_same: [], conflicts: [], errors: []}, fn row, acc ->
      external_id = row["external_id"] || row[:external_id]

      case find_by_external_id(user_id, external_id) do
        nil ->
          case Hub.save(user_id, nil, stringify(row)) do
            {:ok, entry} -> %{acc | created: [entry | acc.created]}
            {:error, changeset} -> %{acc | errors: [{external_id, changeset} | acc.errors]}
          end

        existing ->
          if same_activity?(existing, row) do
            %{acc | skipped_same: [existing | acc.skipped_same]}
          else
            %{acc | conflicts: [%{existing: existing, incoming: stringify(row)} | acc.conflicts]}
          end
      end
    end)
    |> then(fn acc ->
      %{
        acc
        | created: Enum.reverse(acc.created),
          skipped_same: Enum.reverse(acc.skipped_same),
          conflicts: Enum.reverse(acc.conflicts),
          errors: Enum.reverse(acc.errors)
      }
    end)
  end

  @doc "Fetch OneNote page HTML for a mapped customer when Graph token is configured."
  def fetch_customer_html(customer_name, opts \\ []) do
    with %{page_id: page_id} <- customer(customer_name) || :unknown,
         {:ok, token} <- OneNote.resolve_token(opts),
         {:ok, html} <- OneNote.get_page_content(token, page_id, opts) do
      {:ok, html}
    else
      :unknown -> {:error, :unknown_customer}
      {:error, reason} -> {:error, reason}
    end
  end

  def find_by_external_id(_user_id, nil), do: nil
  def find_by_external_id(_user_id, ""), do: nil

  def find_by_external_id(user_id, external_id) do
    Repo.one(
      from e in HubEntry,
        where: e.user_id == ^user_id and e.external_id == ^external_id
    )
  end

  defp parse_table_row(line, customer) do
    cells =
      line
      |> String.trim()
      |> String.trim_leading("|")
      |> String.trim_trailing("|")
      |> String.split("|")
      |> Enum.map(&String.trim/1)

    with [id, date, work | rest] <- cells,
         true <- Regex.match?(@record_id, id),
         false <- String.starts_with?(id, "---") or id == "Kayıt ID" do
      hours = Enum.at(rest, 0)
      result = Enum.at(rest, 1)
      next = Enum.at(rest, 2)

      %{
        "kind" => "activity",
        "external_id" => id,
        "title" => "#{id} · #{work}",
        "category" => customer,
        "work_date" => normalize_date(date) || date_from_record_id(id),
        "minutes" => hours_to_minutes(hours),
        "status" => "open",
        "body" =>
          Enum.reject(["Sonuç: #{result}", next && "Sonraki adım: #{next}"], &is_nil/1)
          |> Enum.join("\n"),
        "url" => nil
      }
    else
      _ -> nil
    end
  end

  defp same_activity?(existing, row) do
    row = stringify(row)

    existing.title == row["title"] and
      existing.category == row["category"] and
      to_string(existing.work_date) == to_string(row["work_date"]) and
      existing.minutes == (row["minutes"] || 0) and
      (existing.body || "") == (row["body"] || "")
  end

  defp stringify(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp extract_snippet(text, id) do
    case String.split(text, id, parts: 2) do
      [_, rest] ->
        (id <> String.slice(rest, 0, 220))
        |> String.trim()

      _ ->
        id
    end
  end

  defp title_from_snippet(id, snippet) do
    rest =
      snippet
      |> String.replace_prefix(id, "")
      |> String.trim_leading(" ·")
      |> String.trim_leading("-")
      |> String.trim()
      |> String.slice(0, 120)

    if rest == "", do: id, else: "#{id} · #{rest}"
  end

  defp date_from_record_id(id) do
    case Regex.run(~r/-(\d{4})(\d{2})(\d{2})-/, id) do
      [_, y, m, d] -> "#{y}-#{m}-#{d}"
      _ -> nil
    end
  end

  defp normalize_date(date) do
    case Date.from_iso8601(String.trim(date || "")) do
      {:ok, d} -> Date.to_iso8601(d)
      _ -> nil
    end
  end

  defp hours_to_minutes(nil), do: 0

  defp hours_to_minutes(value) when is_binary(value) do
    trimmed = String.trim(value)

    cond do
      trimmed == "" ->
        0

      Regex.match?(~r/belirtilmedi|n\/a|yok/i, trimmed) ->
        0

      match = Regex.run(~r/(\d+(?:[.,]\d+)?)/, trimmed) ->
        {hours, _} =
          match |> Enum.at(1) |> String.replace(",", ".") |> Float.parse()

        round(hours * 60)

      true ->
        0
    end
  end

  defp hours_to_minutes(value) when is_number(value), do: round(value * 60)

  defp minutes_from_snippet(snippet) do
    cond do
      match = Regex.run(~r/(\d+(?:[.,]\d+)?)\s*saat/i, snippet) ->
        hours_to_minutes(Enum.at(match, 1))

      match = Regex.run(~r/(\d+)\s*dk/i, snippet) ->
        String.to_integer(Enum.at(match, 1))

      true ->
        0
    end
  end
end
