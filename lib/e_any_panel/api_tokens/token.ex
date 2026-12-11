defmodule EAnyPanel.ApiTokens.Token do
  use Ecto.Schema
  import Ecto.Changeset

  schema "api_tokens" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :name, :string
    field :token_hash, :string
    field :token_prefix, :string
    field :scopes, {:array, :string}, default: []
    field :last_used_at, :utc_datetime
    field :revoked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(token, attrs) do
    token
    |> cast(attrs, [:name, :scopes])
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> update_change(:name, &String.trim/1)
    |> normalize_scopes()
  end

  defp normalize_scopes(changeset) do
    case get_change(changeset, :scopes) do
      nil ->
        changeset

      scopes when is_list(scopes) ->
        put_change(
          changeset,
          :scopes,
          scopes |> Enum.map(&to_string/1) |> Enum.map(&String.trim/1) |> Enum.reject(&(&1 == ""))
        )

      _ ->
        add_error(changeset, :scopes, "must be a list")
    end
  end
end
