defmodule EAnyPanel.Hub do
  @moduledoc "Owner-scoped notes, links and daily work records. Bodies are encrypted at rest."
  import Ecto.Query
  alias EAnyPanel.{Repo, HubEntry}

  def list(user_id, kind, query, month) do
    entries =
      Repo.all(
        from e in HubEntry,
          where: e.user_id == ^user_id and e.kind == ^kind,
          order_by: [desc: e.pinned, desc: e.work_date, desc: e.updated_at, desc: e.id]
      )

    term = String.downcase(String.trim(query))

    Enum.filter(entries, fn e ->
      month_match =
        kind != "activity" or month == "" or
          (e.work_date && String.starts_with?(Date.to_iso8601(e.work_date), month))

      text_match =
        term == "" or
          Enum.any?(
            [e.title, e.body, e.category, e.tags, e.ticket_no, e.transport_no, e.sap_module],
            &String.contains?(String.downcase(&1 || ""), term)
          )

      month_match and text_match
    end)
  end

  def toggle_pin(user_id, id) do
    entry = get!(user_id, id)
    entry |> HubEntry.changeset(%{pinned: !entry.pinned}) |> Repo.update()
  end

  def get!(user_id, id),
    do: Repo.one!(from e in HubEntry, where: e.id == ^id and e.user_id == ^user_id)

  def save(user_id, nil, attrs) do
    attrs = ensure_private_default(attrs)

    case %HubEntry{user_id: user_id} |> HubEntry.changeset(attrs) |> Repo.insert() do
      {:ok, entry} ->
        _ = EAnyPanel.Notes.MdMirror.sync_if_enabled(user_id, entry)
        {:ok, entry}

      other ->
        other
    end
  end

  def save(user_id, id, attrs) do
    # Visibility can only leave private through Sharing.share!/3, never via save/3.
    attrs =
      attrs
      |> stringify()
      |> Map.drop(["visibility", "public_slug", "shared_at", "md_mirror", "md_folder"])

    case get!(user_id, id) |> HubEntry.changeset(attrs) |> Repo.update() do
      {:ok, entry} ->
        _ = EAnyPanel.Notes.MdMirror.sync_if_enabled(user_id, entry)
        {:ok, entry}

      other ->
        other
    end
  end

  def delete(user_id, id) do
    entry = get!(user_id, id)
    _ = EAnyPanel.Notes.MdMirror.remove(user_id, entry)
    _ = EAnyPanel.Domains.delete_for_note(user_id, entry.id)
    Repo.delete(entry)
  end

  def get_for_reader(actor, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} ->
        case Repo.get(HubEntry, int) do
          nil ->
            {:error, :not_found}

          entry ->
            case EAnyPanel.Privacy.authorize_read!(actor, entry) do
              :ok -> {:ok, entry}
              {:error, reason} -> {:error, reason}
            end
        end

      _ ->
        {:error, :not_found}
    end
  end

  defp ensure_private_default(attrs) do
    attrs
    |> stringify()
    |> Map.put("visibility", "private")
    |> Map.put("public_slug", nil)
    |> Map.put("shared_at", nil)
  end

  defp stringify(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  def totals(entries) do
    entries
    |> Enum.group_by(&(&1.category || "Genel"))
    |> Enum.map(fn {name, rows} ->
      %{
        name: name,
        minutes: Enum.sum(Enum.map(rows, & &1.minutes)),
        count: length(rows),
        open: Enum.count(rows, &(&1.status != "done"))
      }
    end)
    |> Enum.sort_by(& &1.name)
  end

  @doc "Activities for a calendar day (Europe/Istanbul date recommended)."
  def activities_on(user_id, %Date{} = day) do
    Repo.all(
      from e in HubEntry,
        where: e.user_id == ^user_id and e.kind == "activity" and e.work_date == ^day,
        order_by: [desc: e.updated_at, desc: e.id]
    )
  end

  @doc "Open or waiting tickets (activities), newest first."
  def open_tickets(user_id) do
    Repo.all(
      from e in HubEntry,
        where:
          e.user_id == ^user_id and e.kind == "activity" and e.status in ^["open", "waiting"],
        order_by: [desc: e.pinned, desc: e.work_date, desc: e.updated_at, desc: e.id]
    )
  end

  @doc "Distinct customer names from activities plus known bridge customers."
  def customer_names(user_id) do
    known =
      EAnyPanel.Hub.NotingenBridge.customers()
      |> Enum.map(& &1.name)

    from_db =
      Repo.all(
        from e in HubEntry,
          where: e.user_id == ^user_id and e.kind == "activity" and not is_nil(e.category),
          distinct: true,
          select: e.category,
          order_by: [asc: e.category]
      )

    (known ++ from_db)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.sort_by(&String.downcase/1)
  end

  # SAP consultant workday: 8 saat = 1 gün.
  @workday_hours 8
  @workday_minutes @workday_hours * 60

  @doc "Workday length in minutes (8 saat = 1 gün)."
  def workday_minutes, do: @workday_minutes

  @doc """
  Parse a one-line SAP activity draft.

  Examples:
  - \"2 saat, Köksan, QAS, talep 4512 FI\"
  - \"1 gün, Gratis, talep 88\" (1 gün = 8 saat)
  Returns a string-keyed attrs map suitable for Hub.save/3.
  """
  def parse_quick_activity(line, %Date{} = default_day) when is_binary(line) do
    text = String.trim(line)

    minutes =
      cond do
        match = Regex.run(~r/(\d+(?:[.,]\d+)?)\s*(?:gün|gun|day|days)/iu, text) ->
          days_to_minutes(Enum.at(match, 1))

        true ->
          hours =
            case Regex.run(~r/(\d+(?:[.,]\d+)?)\s*(?:saat|sa\.?|h|hour|hours)/iu, text) do
              [_, h] -> hours_to_minutes(h)
              _ -> 0
            end

          mins =
            case Regex.run(~r/(\d+)\s*(?:dk|dakika|min)/iu, text) do
              [_, m] -> String.to_integer(m)
              _ -> 0
            end

          hours + mins
      end

    ticket_no =
      cond do
        match = Regex.run(~r/(?:talep|ticket|req)\s*[#:.]?\s*([A-Za-z0-9_-]+)/iu, text) ->
          Enum.at(match, 1)

        match = Regex.run(~r/#([A-Za-z0-9_-]+)/, text) ->
          Enum.at(match, 1)

        true ->
          nil
      end

    # Prefer explicit transport|cts. Bare "tr" needs a separator so TRM ≠ transport.
    transport_no =
      cond do
        match = Regex.run(~r/(?:transport|cts)\s*[#:.]?\s*([A-Za-z0-9_-]+)/iu, text) ->
          Enum.at(match, 1)

        match = Regex.run(~r/\btr(?:\s*[#:.]+\s*|\s+)([A-Za-z0-9_-]+)\b/iu, text) ->
          Enum.at(match, 1)

        true ->
          nil
      end

    sap_module =
      case Regex.run(
             ~r/\b(FI|CO|MM|SD|PP|QM|PM|HR|TRM|BASIS|RE-FX|IFRS\s*16|ABAP)\b/iu,
             text
           ) do
        [_, mod] -> String.upcase(String.replace(mod, ~r/\s+/, " "))
        _ -> nil
      end

    customers = customer_names_seed()

    category =
      Enum.find(customers, fn name ->
        String.contains?(String.downcase(text), String.downcase(name))
      end)

    title =
      text
      |> String.replace(~r/(\d+(?:[.,]\d+)?)\s*(?:gün|gun|day|days)/iu, "")
      |> String.replace(~r/(\d+(?:[.,]\d+)?)\s*(?:saat|sa\.?|h|hour|hours)/iu, "")
      |> String.replace(~r/(\d+)\s*(?:dk|dakika|min)/iu, "")
      |> String.replace(~r/(?:talep|ticket|req)\s*[#:.]?\s*[A-Za-z0-9_-]+/iu, "")
      |> String.replace(~r/(?:transport|cts)\s*[#:.]?\s*[A-Za-z0-9_-]+/iu, "")
      |> String.replace(~r/\btr(?:\s*[#:.]+\s*|\s+)[A-Za-z0-9_-]+\b/iu, "")
      |> String.trim(" ,;-")
      |> case do
        "" -> if ticket_no, do: "Talep #{ticket_no}", else: "Aktivite"
        other -> other
      end

    %{
      "kind" => "activity",
      "title" => String.slice(title, 0, 250),
      "category" => category || "Genel",
      "work_date" => Date.to_iso8601(default_day),
      "minutes" => minutes,
      "status" => "open",
      "ticket_no" => ticket_no,
      "transport_no" => transport_no,
      "sap_module" => sap_module,
      "billable" => true,
      "body" => text
    }
  end

  defp customer_names_seed do
    EAnyPanel.Hub.NotingenBridge.customers()
    |> Enum.map(& &1.name)
  end

  defp hours_to_minutes(value) when is_binary(value) do
    value
    |> String.replace(",", ".")
    |> Float.parse()
    |> case do
      {n, _} -> round(n * 60)
      :error -> 0
    end
  end

  defp days_to_minutes(value) when is_binary(value) do
    value
    |> String.replace(",", ".")
    |> Float.parse()
    |> case do
      {n, _} -> round(n * @workday_minutes)
      :error -> 0
    end
  end
end
