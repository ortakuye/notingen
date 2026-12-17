defmodule EAnyPanel.Matchmaking do
  @moduledoc """
  Opt-in matchmaking using only match-profile fields. Mutual accept opens a chat.
  Never reads notes/passwords.
  """

  import Ecto.Query
  alias EAnyPanel.{Messaging, Repo}
  alias EAnyPanel.Matchmaking.{Intent, Profile}

  def get_or_create_profile(user_id) do
    case Repo.get_by(Profile, user_id: user_id) do
      nil ->
        %Profile{user_id: user_id}
        |> Profile.changeset(%{})
        |> Repo.insert!()

      profile ->
        profile
    end
  end

  def update_profile(user_id, attrs) do
    get_or_create_profile(user_id)
    |> Profile.changeset(attrs)
    |> Repo.update()
  end

  def suggestions(user_id, limit \\ 20) do
    me = get_or_create_profile(user_id)

    if me.discoverable do
      my_tokens = tokens(me.seeks) ++ tokens(me.tags)
      pending_ids = pending_peer_ids(user_id)

      query =
        from p in Profile,
          where: p.user_id != ^user_id and p.discoverable == true,
          limit: ^limit,
          preload: [:user]

      query =
        if pending_ids == [] do
          query
        else
          from p in query, where: p.user_id not in ^pending_ids
        end

      Repo.all(query)
      |> Enum.map(fn p ->
        reason = match_reason(my_tokens, p)
        Map.put(p, :match_reason, reason)
      end)
      |> Enum.filter(&(&1.match_reason != ""))
      |> Enum.sort_by(&String.length(&1.match_reason), :desc)
    else
      []
    end
  end

  defp pending_peer_ids(user_id) do
    Repo.all(
      from i in Intent,
        where: i.from_user_id == ^user_id and i.status in ["pending", "accepted"],
        select: i.to_user_id
    )
  end

  def express_interest(from_id, to_id, reason \\ "") when from_id != to_id do
    %Intent{}
    |> Intent.changeset(%{
      from_user_id: from_id,
      to_user_id: to_id,
      status: "pending",
      reason: reason
    })
    |> Repo.insert(
      on_conflict: {:replace, [:reason, :status, :updated_at]},
      conflict_target: [:from_user_id, :to_user_id]
    )
  end

  def incoming(user_id) do
    Repo.all(
      from i in Intent,
        where: i.to_user_id == ^user_id and i.status == "pending",
        preload: [:from_user],
        order_by: [desc: i.inserted_at]
    )
  end

  def accept(user_id, from_user_id) do
    intent =
      Repo.get_by!(Intent, from_user_id: from_user_id, to_user_id: user_id)

    {:ok, intent} =
      intent
      |> Intent.changeset(%{status: "accepted"})
      |> Repo.update()

    {:ok, conv} = Messaging.ensure_direct(user_id, from_user_id)
    {:ok, intent, conv}
  end

  def decline(user_id, from_user_id) do
    intent = Repo.get_by!(Intent, from_user_id: from_user_id, to_user_id: user_id)

    intent
    |> Intent.changeset(%{status: "declined"})
    |> Repo.update()
  end

  defp tokens(text) do
    text
    |> to_string()
    |> String.downcase()
    |> String.split(~r/[^a-z0-9ğüşıöç]+/u, trim: true)
    |> Enum.uniq()
  end

  defp match_reason(my_tokens, %Profile{} = other) do
    their = MapSet.new(tokens(other.offers) ++ tokens(other.tags) ++ tokens(other.headline))
    mine = MapSet.new(my_tokens)

    overlap =
      MapSet.intersection(mine, their)
      |> MapSet.to_list()
      |> Enum.take(4)

    cond do
      overlap != [] ->
        "Ortak: " <> Enum.join(overlap, ", ")

      to_string(other.headline) != "" ->
        "Profil: #{String.slice(other.headline, 0, 60)}"

      true ->
        ""
    end
  end
end
