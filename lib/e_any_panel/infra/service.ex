defmodule EAnyPanel.Infra.Service do
  use Ecto.Schema
  import Ecto.Changeset

  @kinds ~w(docker app proxy db volume stack link monitor shell)
  @roles ~w(panel site vault postgres nginx monitor desktop other)

  schema "infra_services" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :host, EAnyPanel.Infra.Host
    belongs_to :personal_password, EAnyPanel.PersonalPassword

    field :name, :string
    field :kind, :string, default: "app"
    field :role, :string
    field :group_name, :string
    field :url, :string
    field :stack_path, :string
    field :container_name, :string
    field :image, :string
    field :ports, :string
    field :connect_hint, :string
    # Inventory hints only — not secrets.
    field :notes, :string
    field :sort_order, :integer, default: 0

    timestamps(type: :utc_datetime)
  end

  def kinds, do: @kinds
  def roles, do: @roles

  def changeset(service, attrs) do
    service
    |> cast(attrs, [
      :name,
      :kind,
      :role,
      :group_name,
      :url,
      :stack_path,
      :container_name,
      :image,
      :ports,
      :connect_hint,
      :personal_password_id,
      :notes,
      :sort_order,
      :host_id
    ])
    |> update_change(:name, &trim/1)
    |> update_change(:url, &blank_to_nil/1)
    |> update_change(:stack_path, &blank_to_nil/1)
    |> update_change(:container_name, &blank_to_nil/1)
    |> update_change(:image, &blank_to_nil/1)
    |> update_change(:ports, &blank_to_nil/1)
    |> update_change(:notes, &blank_to_nil/1)
    |> update_change(:role, &blank_to_nil/1)
    |> update_change(:group_name, &blank_to_nil/1)
    |> update_change(:connect_hint, &blank_to_nil/1)
    |> validate_required([:name, :kind, :host_id])
    |> validate_inclusion(:kind, @kinds)
    |> validate_inclusion(:role, @roles ++ [nil])
    |> validate_length(:name, max: 120)
    |> validate_url()
    |> unique_constraint([:host_id, :name])
  end

  defp validate_url(changeset) do
    case get_change(changeset, :url) || get_field(changeset, :url) do
      nil ->
        changeset

      url when is_binary(url) ->
        if String.match?(url, ~r/^https?:\/\/[^\s]+$/i) do
          changeset
        else
          add_error(changeset, :url, "http veya https bağlantısı girin")
        end

      _ ->
        changeset
    end
  end

  defp trim(nil), do: nil
  defp trim(v) when is_binary(v), do: String.trim(v)
  defp trim(v), do: v

  defp blank_to_nil(nil), do: nil

  defp blank_to_nil(v) when is_binary(v) do
    case String.trim(v) do
      "" -> nil
      t -> t
    end
  end

  defp blank_to_nil(v), do: v
end
