defmodule EAnyPanel.HubEntry do
  use Ecto.Schema
  import Ecto.Changeset

  schema "hub_entries" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :kind, :string, default: "note"
    field :title, :string
    field :body, EAnyPanel.Vault.EncryptedString
    field :category, :string
    field :url, :string
    field :work_date, :date
    field :minutes, :integer, default: 0
    field :status, :string, default: "open"
    field :external_id, :string
    timestamps(type: :utc_datetime)
  end

  def changeset(entry, attrs) do
    entry
    |> cast(attrs, [
      :kind,
      :title,
      :body,
      :category,
      :url,
      :work_date,
      :minutes,
      :status,
      :external_id
    ])
    |> validate_required([:kind, :title, :status, :minutes])
    |> validate_inclusion(:kind, ~w(note activity link))
    |> validate_inclusion(:status, ~w(open waiting done))
    |> validate_length(:title, max: 250)
    |> validate_length(:body, max: 200_000)
    |> validate_length(:category, max: 100)
    |> validate_length(:external_id, max: 80)
    |> validate_number(:minutes, greater_than_or_equal_to: 0, less_than_or_equal_to: 1440)
    |> validate_format(:url, ~r/^https?:\/\/[^\s]+$/i,
      message: "http veya https bağlantısı girin"
    )
    |> unique_constraint([:user_id, :external_id], name: :hub_entries_user_id_external_id_index)
    |> required_for_kind()
  end

  defp required_for_kind(changeset) do
    case get_field(changeset, :kind) do
      "activity" -> validate_required(changeset, [:work_date, :category])
      "link" -> validate_required(changeset, [:url])
      _ -> changeset
    end
  end
end
