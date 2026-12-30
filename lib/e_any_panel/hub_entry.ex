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
    field :ticket_no, :string
    field :transport_no, :string
    field :sap_module, :string
    field :billable, :boolean, default: true
    field :external_id, :string
    field :pinned, :boolean, default: false
    field :tags, :string, default: ""
    field :visibility, :string, default: "private"
    field :public_slug, :string
    field :shared_at, :utc_datetime
    field :rev, :integer, default: 1
    field :md_mirror, :boolean, default: false
    field :md_folder, :string, default: "notlar"
    field :snippet, :string, virtual: true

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
      :ticket_no,
      :transport_no,
      :sap_module,
      :billable,
      :external_id,
      :pinned,
      :tags,
      :visibility,
      :public_slug,
      :shared_at
    ])
    |> update_change(:tags, &normalize_tags/1)
    |> put_default_visibility()
    |> put_default_billable()
    |> validate_required([:kind, :title, :status, :minutes, :visibility])
    |> validate_inclusion(:kind, ~w(note activity link))
    |> validate_inclusion(:status, ~w(open waiting done))
    |> validate_inclusion(:visibility, EAnyPanel.Privacy.visibilities())
    |> validate_length(:title, max: 250)
    |> validate_length(:body, max: 200_000)
    |> validate_length(:category, max: 100)
    |> validate_length(:tags, max: 250)
    |> validate_length(:ticket_no, max: 80)
    |> validate_length(:transport_no, max: 80)
    |> validate_length(:sap_module, max: 40)
    |> validate_length(:external_id, max: 80)
    # Cap ~21 workdays (8h each); consultants sometimes log multi-day tickets.
    |> validate_number(:minutes, greater_than_or_equal_to: 0, less_than_or_equal_to: 10_080)
    |> validate_format(:url, ~r/^https?:\/\/[^\s]+$/i,
      message: "http veya https bağlantısı girin"
    )
    |> unique_constraint([:user_id, :external_id], name: :hub_entries_user_id_external_id_index)
    |> unique_constraint(:public_slug)
    |> required_for_kind()
  end

  def md_mirror_changeset(entry, attrs) do
    entry
    |> cast(attrs, [:md_mirror, :md_folder])
    |> validate_required([:md_mirror, :md_folder])
    |> validate_inclusion(:md_folder, ~w(notlar sunucular ajanlar))
  end

  defp put_default_visibility(changeset) do
    case get_field(changeset, :visibility) do
      nil -> put_change(changeset, :visibility, "private")
      "" -> put_change(changeset, :visibility, "private")
      _ -> changeset
    end
  end

  defp put_default_billable(changeset) do
    case get_field(changeset, :billable) do
      nil -> put_change(changeset, :billable, true)
      _ -> changeset
    end
  end

  defp required_for_kind(changeset) do
    case get_field(changeset, :kind) do
      "activity" -> validate_required(changeset, [:work_date, :category])
      "link" -> validate_required(changeset, [:url])
      _ -> changeset
    end
  end

  defp normalize_tags(nil), do: ""

  defp normalize_tags(tags) when is_binary(tags) do
    tags
    |> String.split(~r/[,#]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.join(", ")
  end

  defp normalize_tags(tags), do: tags
end
