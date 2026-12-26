defmodule EAnyPanel.DeployGate.Request do
  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(pending approved rejected running succeeded failed rolled_back expired)
  @risks ~w(low medium high)
  @sha_format ~r/\A[0-9a-f]{40}\z/

  schema "deploy_requests" do
    field :target_app, :string, default: "notingen"
    field :branch, :string
    field :commit_sha, :string
    field :title, :string
    field :summary, :string, default: ""
    field :risk_level, :string, default: "medium"
    field :has_migrations, :boolean, default: false
    field :requested_by, :string
    field :status, :string, default: "pending"
    field :approved_by_user_id, :integer
    field :approved_at, :utc_datetime
    field :expires_at, :utc_datetime
    field :ticket_jti, :string
    field :ticket_consumed_at, :utc_datetime
    field :result_log, :string
    field :backup_path, :string
    field :rollback_image, :string

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses
  def risk_levels, do: @risks
  def sha_format, do: @sha_format

  def create_changeset(request, attrs) do
    request
    |> cast(attrs, [
      :target_app,
      :branch,
      :commit_sha,
      :title,
      :summary,
      :risk_level,
      :has_migrations,
      :requested_by
    ])
    |> update_change(:commit_sha, &normalize_sha/1)
    |> update_change(:branch, &trim/1)
    |> update_change(:title, &trim/1)
    |> update_change(:target_app, &trim/1)
    |> update_change(:requested_by, &trim/1)
    |> validate_required([:branch, :commit_sha, :title, :requested_by])
    |> validate_format(:commit_sha, @sha_format, message: "must be a 40-character git SHA")
    |> validate_length(:commit_sha, is: 40)
    |> validate_length(:title, min: 1, max: 200)
    |> validate_length(:summary, max: 4_000)
    |> validate_length(:branch, min: 1, max: 200)
    |> validate_length(:target_app, min: 1, max: 80)
    |> validate_inclusion(:risk_level, @risks)
    |> validate_inclusion(:status, @statuses)
    |> put_change(:status, "pending")
    |> unique_constraint(:ticket_jti)
  end

  defp normalize_sha(nil), do: nil

  defp normalize_sha(sha) when is_binary(sha) do
    sha |> String.trim() |> String.downcase()
  end

  defp normalize_sha(other), do: other

  defp trim(nil), do: nil
  defp trim(value) when is_binary(value), do: String.trim(value)
  defp trim(other), do: other
end
