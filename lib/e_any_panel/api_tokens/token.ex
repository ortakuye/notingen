defmodule EAnyPanel.ApiTokens.Token do
  use Ecto.Schema
  import Ecto.Changeset

  schema "api_tokens" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :name, :string
    field :token_hash, :string
    field :token_prefix, :string
    field :scopes, {:array, :string}, default: []
    field :scopes_text, :string, virtual: true
    field :last_used_at, :utc_datetime
    field :revoked_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(token, attrs) do
    attrs = coerce_scopes_attr(attrs)

    token
    |> cast(attrs, [:name, :scopes, :scopes_text])
    |> validate_required([:name])
    |> validate_length(:name, max: 80)
    |> update_change(:name, &String.trim/1)
    |> put_scopes_from_text()
  end

  defp coerce_scopes_attr(attrs) when is_map(attrs) do
    case Map.get(attrs, "scopes") || Map.get(attrs, :scopes) do
      text when is_binary(text) ->
        attrs
        |> Map.put("scopes_text", text)
        |> Map.delete("scopes")
        |> Map.delete(:scopes)

      list when is_list(list) ->
        attrs

      _ ->
        attrs
    end
  end

  defp coerce_scopes_attr(attrs), do: attrs

  defp put_scopes_from_text(changeset) do
    case get_change(changeset, :scopes_text) do
      nil ->
        case get_change(changeset, :scopes) do
          nil -> changeset
          list when is_list(list) -> put_change(changeset, :scopes, clean_scopes(list))
          _ -> changeset
        end

      text when is_binary(text) ->
        put_change(
          changeset,
          :scopes,
          text |> String.split([",", " ", ";"], trim: true) |> clean_scopes()
        )
    end
  end

  defp clean_scopes(scopes) do
    scopes
    |> Enum.map(&to_string/1)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq()
  end
end
