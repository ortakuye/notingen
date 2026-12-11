defmodule EAnyPanel.Sharing do
  @moduledoc """
  Explicit per-item sharing. Passwords are rejected. Unshare revokes immediately.
  """

  import Ecto.Query
  alias EAnyPanel.{Hub, HubEntry, Privacy, Repo}

  def share_note!(actor, note_id, visibility, confirmed?)
      when visibility in ~w(followers public) do
    unless confirmed?, do: raise(ArgumentError, "explicit confirm required")

    note = Hub.get!(actor.id, note_id)

    case Privacy.authorize_share!(actor, note) do
      {:error, reason} ->
        {:error, reason}

      :ok ->
        slug = if visibility == "public", do: public_slug(), else: nil
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        note
        |> HubEntry.changeset(%{
          visibility: visibility,
          public_slug: slug,
          shared_at: now
        })
        |> Repo.update()
    end
  end

  def share_note!(_actor, _note_id, "private", _), do: {:error, :already_private}
  def share_note!(_, _, _, _), do: {:error, :invalid_visibility}

  def unshare_note!(actor, note_id) do
    note = Hub.get!(actor.id, note_id)

    note
    |> HubEntry.changeset(%{visibility: "private", public_slug: nil, shared_at: nil})
    |> Repo.update()
  end

  def get_public_note(slug) when is_binary(slug) do
    case Repo.one(
           from e in HubEntry,
             where: e.public_slug == ^slug and e.visibility == "public" and e.kind == "note"
         ) do
      nil -> {:error, :not_found}
      entry -> {:ok, entry}
    end
  end

  def share_password(_, _), do: {:error, :forbidden_password}

  defp public_slug do
    :crypto.strong_rand_bytes(9) |> Base.url_encode64(padding: false)
  end
end
