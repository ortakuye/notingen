defmodule EAnyPanel.Notes.StorageSettings do
  use Ecto.Schema
  import Ecto.Changeset

  schema "user_storage_settings" do
    belongs_to :user, EAnyPanel.Accounts.User

    field :default_targets, {:array, :string}, default: ["server"]
    field :auto_sync, :boolean, default: true
    field :github_token, EAnyPanel.Vault.EncryptedString
    field :github_default_owner, :string
    field :github_default_repo, :string
    field :github_default_branch, :string, default: "main"
    field :github_notes_root, :string, default: "Notlar"
    field :dox_enabled, :boolean, default: true
    field :device_id, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(settings, attrs) do
    settings
    |> cast(attrs, [
      :default_targets,
      :auto_sync,
      :github_token,
      :github_default_owner,
      :github_default_repo,
      :github_default_branch,
      :github_notes_root,
      :dox_enabled,
      :device_id
    ])
    |> update_change(:default_targets, &EAnyPanel.Notes.Storage.normalize_targets/1)
    |> validate_required([:default_targets])
  end

  def github_configured?(%__MODULE__{
        github_token: token,
        github_default_owner: o,
        github_default_repo: r
      })
      when is_binary(token) and token != "" and is_binary(o) and o != "" and is_binary(r) and
             r != "" do
    true
  end

  def github_configured?(_), do: false

  # Never expose raw token in maps returned to MCP/UI JSON.
  def public_map(%__MODULE__{} = s) do
    %{
      default_targets: s.default_targets,
      auto_sync: s.auto_sync,
      github_configured: github_configured?(s),
      github_default_owner: s.github_default_owner,
      github_default_repo: s.github_default_repo,
      github_default_branch: s.github_default_branch,
      github_notes_root: s.github_notes_root,
      dox_enabled: s.dox_enabled,
      device_id: s.device_id
    }
  end
end
