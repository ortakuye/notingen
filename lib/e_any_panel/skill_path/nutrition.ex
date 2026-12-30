defmodule EAnyPanel.SkillPath.Nutrition do
  @moduledoc """
  Activity-agnostic nutrition tips and daily checks.

  Catalogs are data keyed by `activity_slug` (`futbol`, `fitness`, `satranc`, …).
  Football is the first built-in pack. Real food, water, sleep, growth.
  No calorie, diet, or supplement language.
  """

  alias EAnyPanel.{Hub, LocalTime, Repo}
  alias EAnyPanel.SkillPath.{Daily, NutritionCheck, Packs, Profile}
  alias EAnyPanel.SkillPath.Nutrition.Catalogs

  @forbidden [
    "kalori",
    "kilo",
    "diyet",
    "supplement",
    "protein tozu",
    "zayıfla",
    "şişman",
    "yağ yak"
  ]

  def default_slug, do: Catalogs.default_slug()
  def catalogs, do: Catalogs.list()
  def catalog(slug), do: Catalogs.get(slug)
  def catalog_for_pack(pack_id), do: Catalogs.for_pack(pack_id)

  def available?(slug_or_pack) do
    not is_nil(Catalogs.get(slug_or_pack) || Catalogs.for_pack(slug_or_pack))
  end

  def resolve_slug(nil, user_id) when is_integer(user_id) do
    pack_id = EAnyPanel.SkillPath.active_pack_id(user_id)
    catalog = Catalogs.for_pack(pack_id)
    (catalog && catalog.activity_slug) || default_slug()
  end

  def resolve_slug(slug, _user_id) when is_binary(slug) and slug != "" do
    case Catalogs.get(slug) do
      %{activity_slug: activity_slug} -> activity_slug
      _ -> slug
    end
  end

  def resolve_slug(_, user_id), do: resolve_slug(nil, user_id)

  def snapshot(user_id, activity \\ nil) do
    slug = resolve_slug(activity, user_id)

    case Catalogs.get(slug) do
      nil ->
        %{
          available?: false,
          activity_slug: slug,
          available_activities: Catalogs.list(),
          categories: [],
          daily_items: [],
          today: empty_today()
        }

      catalog ->
        pack_id = catalog.pack_id
        profile = Repo.get_by(Profile, user_id: user_id, pack_id: pack_id)
        path_id = Daily.active_path_id(profile)
        check = today_row(user_id, catalog.activity_slug)
        items = item_states(catalog, check)
        done_count = Enum.count(items, & &1.done?)

        %{
          available?: true,
          activity_slug: catalog.activity_slug,
          pack_id: pack_id,
          label: catalog.label,
          path_id: path_id,
          idol_tip: path_tip(catalog, path_id),
          categories: catalog.categories,
          daily_items: items,
          available_activities: Catalogs.list(),
          today: %{
            day: Date.to_iso8601(LocalTime.today()),
            done_count: done_count,
            total: length(items),
            complete?: items != [] and done_count == length(items),
            message: progress_message(done_count, length(items)),
            note_id: check && check.note_id
          }
        }
    end
  end

  def toggle(user_id, item_id, activity \\ nil) do
    slug = resolve_slug(activity, user_id)
    item_id = to_string(item_id || "")

    with :ok <- EAnyPanel.SkillPath.require_enabled(user_id),
         %{} = catalog <- Catalogs.get(slug) || {:error, :unknown_activity},
         true <- item_known?(catalog, item_id) || {:error, :unknown_item} do
      {:ok, _} = EAnyPanel.SkillPath.ensure_profile(user_id, catalog.pack_id)
      row = get_or_new(user_id, catalog.activity_slug)
      checks = stringify_keys(row.checks || %{})
      current = truthy?(Map.get(checks, item_id))
      checks = Map.put(checks, item_id, not current)

      {:ok, saved} =
        row
        |> NutritionCheck.changeset(%{
          activity_slug: catalog.activity_slug,
          checked_on: LocalTime.today(),
          checks: checks
        })
        |> Repo.insert_or_update()

      {:ok, %{check: saved, snapshot: snapshot(user_id, catalog.activity_slug)}}
    else
      {:error, reason} -> {:error, reason}
      false -> {:error, :unknown_item}
    end
  end

  def save_note(user_id, attrs \\ %{}, activity \\ nil) do
    attrs = stringify(attrs)
    slug = resolve_slug(attrs["activity"] || attrs["activity_slug"] || activity, user_id)

    with :ok <- EAnyPanel.SkillPath.require_enabled(user_id),
         %{} = catalog <- Catalogs.get(slug) || {:error, :unknown_activity} do
      {:ok, _} = EAnyPanel.SkillPath.ensure_profile(user_id, catalog.pack_id)
      row = get_or_new(user_id, catalog.activity_slug)
      extra = attrs["note"] |> to_string() |> String.trim()
      body = note_body(catalog, row, extra)

      if body == "" do
        {:error, :empty}
      else
        pack = Packs.get(catalog.pack_id) || %{label: catalog.label, id: catalog.pack_id}
        tag = Packs.note_tag(pack)

        {:ok, entry} = save_hub_note(user_id, row.note_id, tag, pack, catalog, body)

        {:ok, saved} =
          row
          |> NutritionCheck.changeset(%{
            activity_slug: catalog.activity_slug,
            checked_on: LocalTime.today(),
            note_id: entry.id
          })
          |> Repo.insert_or_update()

        {:ok, %{check: saved, note: entry, snapshot: snapshot(user_id, catalog.activity_slug)}}
      end
    else
      {:error, reason} -> {:error, reason}
    end
  end

  def safe_copy?(slug \\ nil) do
    catalogs =
      case slug do
        nil -> Catalogs.all()
        value -> List.wrap(Catalogs.get(value))
      end

    blob =
      catalogs
      |> Enum.flat_map(fn catalog ->
        [
          Jason.encode!(catalog.categories),
          Jason.encode!(catalog.daily_items),
          Jason.encode!(catalog.default_tip),
          Jason.encode!(catalog.path_tips)
        ]
      end)
      |> Enum.join(" ")
      |> String.downcase()

    catalogs != [] and Enum.all?(@forbidden, fn word -> not String.contains?(blob, word) end)
  end

  defp path_tip(catalog, path_id) do
    tips = catalog.path_tips || %{}
    Map.get(tips, path_id) || catalog.default_tip
  end

  defp today_row(user_id, activity_slug) do
    Repo.get_by(NutritionCheck,
      user_id: user_id,
      activity_slug: activity_slug,
      checked_on: LocalTime.today()
    )
  end

  defp get_or_new(user_id, activity_slug) do
    case today_row(user_id, activity_slug) do
      nil ->
        %NutritionCheck{
          user_id: user_id,
          activity_slug: activity_slug,
          checked_on: LocalTime.today(),
          checks: %{}
        }

      existing ->
        existing
    end
  end

  defp item_states(catalog, nil) do
    Enum.map(catalog.daily_items, &Map.put(&1, :done?, false))
  end

  defp item_states(catalog, check) do
    checks = stringify_keys(check.checks || %{})

    Enum.map(catalog.daily_items, fn item ->
      Map.put(item, :done?, truthy?(Map.get(checks, item.id)))
    end)
  end

  defp item_known?(catalog, item_id) do
    Enum.any?(catalog.daily_items, &(&1.id == item_id))
  end

  defp progress_message(0, _total), do: "Bugün küçük bir adım yeter."
  defp progress_message(_done, 0), do: "Bugün küçük bir adım yeter."
  defp progress_message(done, total) when done < total, do: "Güzel gidiyor. #{done} / #{total}"
  defp progress_message(_done, _total), do: "Süper! Bugün sporcu gibi baktın kendine."

  defp empty_today do
    %{
      day: Date.to_iso8601(LocalTime.today()),
      done_count: 0,
      total: 0,
      complete?: false,
      message: "Bugün küçük bir adım yeter.",
      note_id: nil
    }
  end

  defp note_body(catalog, row, extra) do
    checks = stringify_keys(row.checks || %{})

    labels =
      catalog.daily_items
      |> Enum.filter(fn item -> truthy?(Map.get(checks, item.id)) end)
      |> Enum.map(& &1.label)

    extra_down = String.downcase(extra)

    duplicate_extra? =
      extra != "" and Enum.any?(labels, &(String.downcase(&1) == extra_down))

    parts =
      []
      |> maybe_add(labels != [], Enum.join(labels, " · "))
      |> maybe_add(extra != "" and not duplicate_extra?, extra)

    Enum.join(parts, "\n")
  end

  defp maybe_add(parts, true, value), do: parts ++ [value]
  defp maybe_add(parts, false, _value), do: parts

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {k, v}
    end)
  end

  defp stringify(_), do: %{}

  defp stringify_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), v}
      {k, v} -> {to_string(k), v}
    end)
  end

  defp stringify_keys(_), do: %{}

  defp truthy?(value) when value in [true, "true", "on", "1", 1], do: true
  defp truthy?(_), do: false

  defp save_hub_note(user_id, note_id, tag, pack, catalog, body) do
    attrs = %{
      "kind" => "note",
      "title" => String.slice("#{tag} · #{catalog.note_title || "Beslenme"}", 0, 250),
      "body" => body,
      "status" => "open",
      "tags" => tag,
      "category" => Packs.note_category(pack)
    }

    case note_id do
      id when is_integer(id) ->
        case Hub.save(user_id, id, attrs) do
          {:error, :not_found} -> Hub.save(user_id, nil, attrs)
          other -> other
        end

      _ ->
        Hub.save(user_id, nil, attrs)
    end
  end
end
