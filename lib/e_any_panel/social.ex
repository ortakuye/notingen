defmodule EAnyPanel.Social do
  @moduledoc """
  Feed of explicitly shared notes. Private notes never appear. Passwords never post.
  """

  import Ecto.Query
  alias EAnyPanel.{Hub, Privacy, Repo}
  alias EAnyPanel.Social.{Comment, Follow, Like, Post}

  def publish_from_note!(actor, note_id) do
    note = Hub.get!(actor.id, note_id)

    with :ok <- Privacy.authorize_share!(actor, note),
         true <- note.visibility in ~w(followers public) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      attrs = %{
        hub_entry_id: note.id,
        visibility: note.visibility,
        body: String.slice((note.body || note.title || "") |> to_string(), 0, 4000),
        public_slug: note.public_slug,
        published_at: now,
        revoked_at: nil
      }

      case Repo.get_by(Post, hub_entry_id: note.id) do
        nil ->
          %Post{user_id: actor.id} |> Post.changeset(attrs) |> Repo.insert()

        post ->
          post |> Post.changeset(attrs) |> Repo.update()
      end
    else
      false -> {:error, :not_shared}
      {:error, reason} -> {:error, reason}
    end
  end

  def revoke_for_note!(actor, note_id) do
    note = Hub.get!(actor.id, note_id)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    from(p in Post, where: p.hub_entry_id == ^note.id and p.user_id == ^actor.id)
    |> Repo.update_all(set: [revoked_at: now, visibility: "private", updated_at: now])

    :ok
  end

  def feed_for(user_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 40)
    following_ids = following_ids(user_id)

    Repo.all(
      from p in Post,
        where:
          is_nil(p.revoked_at) and
            (p.visibility == "public" or
               (p.visibility == "followers" and p.user_id in ^following_ids) or
               p.user_id == ^user_id),
        order_by: [desc: p.published_at, desc: p.id],
        limit: ^limit,
        preload: [:user, :likes, comments: :user]
    )
  end

  def follow!(follower_id, followed_id) when follower_id != followed_id do
    %Follow{}
    |> Follow.changeset(%{follower_id: follower_id, followed_id: followed_id})
    |> Repo.insert(on_conflict: :nothing)
  end

  def unfollow!(follower_id, followed_id) do
    from(f in Follow, where: f.follower_id == ^follower_id and f.followed_id == ^followed_id)
    |> Repo.delete_all()

    :ok
  end

  def following_ids(user_id) do
    Repo.all(from f in Follow, where: f.follower_id == ^user_id, select: f.followed_id)
  end

  def like!(user_id, post_id) do
    %Like{}
    |> Like.changeset(%{user_id: user_id, social_post_id: post_id})
    |> Repo.insert(on_conflict: :nothing)
  end

  def unlike!(user_id, post_id) do
    from(l in Like, where: l.user_id == ^user_id and l.social_post_id == ^post_id)
    |> Repo.delete_all()

    :ok
  end

  def comment!(user_id, post_id, body) do
    %Comment{}
    |> Comment.changeset(%{
      user_id: user_id,
      social_post_id: post_id,
      body: String.trim(body || "")
    })
    |> Repo.insert()
  end

  # Unique on hub_entry_id may not exist; ensure publish upsert works even without it.
  def ensure_post_unique_index! do
    :ok
  end
end
