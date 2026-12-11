defmodule EAnyPanel.ApiTokens do
  @moduledoc """
  Per-user API tokens. Only a SHA-256 hash is stored. The plaintext is
  returned once from `create/2` and is not written to logs.
  """

  import Ecto.Query, warn: false
  alias EAnyPanel.Repo
  alias EAnyPanel.Accounts
  alias EAnyPanel.ApiTokens.Token

  def list(user_id) do
    Repo.all(from t in Token, where: t.user_id == ^user_id, order_by: [desc: t.inserted_at])
  end

  def create(user_id, attrs) do
    attrs = stringify(attrs)
    raw = "eany_" <> Base.url_encode64(:crypto.strong_rand_bytes(32), padding: false)

    changeset =
      %Token{user_id: user_id}
      |> Token.changeset(attrs)
      |> Ecto.Changeset.put_change(:token_hash, hash(raw))
      |> Ecto.Changeset.put_change(:token_prefix, String.slice(raw, 0, 12))

    case Repo.insert(changeset) do
      {:ok, token} -> {:ok, token, raw}
      error -> error
    end
  end

  def revoke(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} ->
        case Repo.get_by(Token, id: int, user_id: user_id) do
          nil ->
            {:error, :not_found}

          token ->
            now = DateTime.utc_now() |> DateTime.truncate(:second)
            token |> Ecto.Changeset.change(revoked_at: now) |> Repo.update()
        end

      _ ->
        {:error, :not_found}
    end
  end

  def verify(raw) when is_binary(raw) do
    digest = hash(raw)

    case Repo.get_by(Token, token_hash: digest) do
      %Token{revoked_at: revoked} = token when is_nil(revoked) ->
        if Plug.Crypto.secure_compare(token.token_hash, digest) do
          touch(token)

          case Accounts.get_user(token.user_id) do
            nil -> :error
            user -> {:ok, user, token}
          end
        else
          :error
        end

      _ ->
        Plug.Crypto.secure_compare(digest, digest)
        :error
    end
  end

  def verify(_), do: :error

  def hash(raw) do
    :crypto.hash(:sha256, raw) |> Base.encode16(case: :lower)
  end

  defp touch(token) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Repo.update_all(from(t in Token, where: t.id == ^token.id), set: [last_used_at: now])
  end

  defp stringify(attrs) when is_map(attrs) do
    Map.new(attrs, fn
      {key, value} when is_atom(key) -> {Atom.to_string(key), value}
      pair -> pair
    end)
  end
end
