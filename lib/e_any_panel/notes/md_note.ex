defmodule EAnyPanel.Notes.MdNote do
  use Ecto.Schema
  import Ecto.Changeset

  @targets EAnyPanel.Notes.Storage.targets()
  @statuses ~w(current pending syncing error conflict local_only)

  schema "md_notes" do
    belongs_to :user, EAnyPanel.Accounts.User
    belongs_to :hub_entry, EAnyPanel.HubEntry

    field :note_uid, Ecto.UUID
    field :title, :string
    field :folder_path, :string, default: ""
    field :filename, :string, default: "note.md"
    field :body, EAnyPanel.Vault.EncryptedString
    field :revision, :integer, default: 1
    field :parent_revision, :integer
    field :content_hash, :string, default: ""
    field :storage_targets, {:array, :string}, default: ["server"]
    field :sync_status, :string, default: "local_only"
    field :device_states, :map, default: %{}
    field :last_synced_at, :utc_datetime
    field :deleted_at, :utc_datetime
    field :local_path_hint, :string
    field :github_owner, :string
    field :github_repo, :string
    field :github_path, :string
    field :github_sha, :string
    field :favorite, :boolean, default: false
    field :pinned, :boolean, default: false
    field :auto_sync, :boolean, default: true
    field :dox_managed, :boolean, default: false

    # Dates: on create only document_date is auto-filled (today).
    # due_at / completed_at / reminder_at stay nil until the user sets them.
    field :document_date, :date
    field :due_at, :utc_datetime
    field :completed_at, :utc_datetime
    field :reminder_at, :utc_datetime
    field :timezone, :string, default: "Europe/Istanbul"
    field :all_day, :boolean, default: true
    field :recurrence, :string, default: "none"
    field :workflow_status, :string, default: "note"
    field :priority, :string, default: "normal"
    field :customer, :string
    field :project, :string
    field :sap_module, :string
    field :planned_minutes, :integer
    field :actual_minutes, :integer
    field :calendar_color, :string
    field :personal, :boolean, default: false

    timestamps(type: :utc_datetime)
  end

  @workflow_statuses ~w(note planned open in_progress waiting done cancelled archived)
  @priorities ~w(low normal high urgent)

  def changeset(note, attrs) do
    note
    |> cast(attrs, [
      :title,
      :folder_path,
      :filename,
      :body,
      :revision,
      :parent_revision,
      :content_hash,
      :storage_targets,
      :sync_status,
      :device_states,
      :last_synced_at,
      :deleted_at,
      :local_path_hint,
      :github_owner,
      :github_repo,
      :github_path,
      :github_sha,
      :hub_entry_id,
      :favorite,
      :pinned,
      :auto_sync,
      :dox_managed,
      :document_date,
      :due_at,
      :completed_at,
      :reminder_at,
      :timezone,
      :all_day,
      :recurrence,
      :workflow_status,
      :priority,
      :customer,
      :project,
      :sap_module,
      :planned_minutes,
      :actual_minutes,
      :calendar_color,
      :personal
    ])
    |> maybe_put_uid()
    |> maybe_default_document_date()
    |> update_change(:folder_path, &normalize_folder/1)
    |> update_change(:filename, &normalize_filename/1)
    |> update_change(:storage_targets, &EAnyPanel.Notes.Storage.normalize_targets/1)
    |> validate_required([:title, :note_uid, :filename, :storage_targets, :sync_status])
    |> validate_inclusion(:sync_status, @statuses)
    |> validate_inclusion(:workflow_status, @workflow_statuses)
    |> validate_inclusion(:priority, @priorities)
    |> validate_length(:title, max: 250)
    |> validate_length(:folder_path, max: 400)
    |> validate_length(:filename, max: 200)
    |> validate_length(:body, max: 500_000)
    |> validate_targets()
  end

  # New notes get one date (document_date = today). Do not invent due/completed.
  defp maybe_default_document_date(changeset) do
    if get_field(changeset, :id) == nil and get_field(changeset, :document_date) == nil do
      put_change(changeset, :document_date, EAnyPanel.LocalTime.today())
    else
      changeset
    end
  end

  defp maybe_put_uid(changeset) do
    case get_field(changeset, :note_uid) do
      nil -> put_change(changeset, :note_uid, Ecto.UUID.generate())
      _ -> changeset
    end
  end

  defp validate_targets(changeset) do
    targets = get_field(changeset, :storage_targets) || []

    invalid = Enum.reject(targets, &(&1 in @targets))

    if invalid == [] do
      changeset
    else
      add_error(changeset, :storage_targets, "geçersiz hedef: #{Enum.join(invalid, ",")}")
    end
  end

  defp normalize_folder(nil), do: ""

  defp normalize_folder(folder) do
    folder
    |> to_string()
    |> String.trim()
    |> String.replace("\\", "/")
    |> String.trim("/")
  end

  defp normalize_filename(nil), do: "note.md"

  defp normalize_filename(name) do
    name = name |> to_string() |> String.trim() |> String.replace(~r/[\\\/]/, "-")

    cond do
      name == "" -> "note.md"
      String.ends_with?(String.downcase(name), ".md") -> name
      true -> name <> ".md"
    end
  end
end
