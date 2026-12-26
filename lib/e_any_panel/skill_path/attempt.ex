defmodule EAnyPanel.SkillPath.Attempt do
  @moduledoc """
  Activity-agnostic drill submission. Football, fitness, yoga, chess and later
  packs share this table. `pack_id` stays for the Gelişim Yolu engine;
  `activity_slug` is the public activity key (`futbol`, `fitness`, `satranc`).
  """

  use Ecto.Schema
  import Ecto.Changeset

  @statuses ~w(pending ai_requested approved retry_needed)
  @media_kinds ~w(upload_video upload_photo youtube_url)
  @reviewer_kinds ~w(human ai)
  @reviewer_roles ~w(antrenor veli ogretmen kaptan arkadas ai)

  schema "activity_submissions" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :activity_slug, :string
    field :pack_id, :string
    field :track_slug, :string
    field :drill_id, :string
    field :node_id, :string
    field :media_kind, :string
    field :media_relpath, :string
    field :media_url, :string
    field :player_note, :string, default: ""
    field :status, :string, default: "pending"
    field :feedback, :string, default: ""
    field :stars, :integer
    field :reviewer_kind, :string
    field :reviewer_role, :string
    field :reviewer_name, :string, default: ""
    field :reviewer_user_id, :integer
    field :note_id, :integer
    field :message_id, :integer
    field :conversation_id, :integer
    field :content_type, :string
    field :byte_size, :integer
    field :original_filename, :string
    field :legacy_attempt_id, :integer
    field :ai_requested_at, :utc_datetime
    field :reviewed_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def statuses, do: @statuses
  def media_kinds, do: @media_kinds
  def reviewer_kinds, do: @reviewer_kinds
  def reviewer_roles, do: @reviewer_roles
  def open_statuses, do: ~w(pending ai_requested)

  def move_id(%__MODULE__{drill_id: id}), do: id
  def video_relpath(%__MODULE__{media_relpath: rel}), do: rel
  def video_url(%__MODULE__{media_url: url}), do: url

  def changeset(attempt, attrs) do
    attrs = sync_aliases(attrs)

    attempt
    |> cast(attrs, [
      :activity_slug,
      :pack_id,
      :track_slug,
      :drill_id,
      :node_id,
      :media_kind,
      :media_relpath,
      :media_url,
      :player_note,
      :status,
      :feedback,
      :stars,
      :reviewer_kind,
      :reviewer_role,
      :reviewer_name,
      :reviewer_user_id,
      :note_id,
      :message_id,
      :conversation_id,
      :content_type,
      :byte_size,
      :original_filename,
      :legacy_attempt_id,
      :ai_requested_at,
      :reviewed_at
    ])
    |> validate_required([:activity_slug, :pack_id, :drill_id, :status])
    |> validate_inclusion(:status, @statuses)
    |> validate_inclusion(:media_kind, @media_kinds)
    |> validate_inclusion(:reviewer_kind, @reviewer_kinds)
    |> validate_inclusion(:reviewer_role, @reviewer_roles)
    |> validate_number(:stars, greater_than_or_equal_to: 1, less_than_or_equal_to: 3)
    |> validate_length(:player_note, max: 280)
    |> validate_length(:feedback, max: 280)
    |> validate_length(:reviewer_name, max: 80)
    |> validate_length(:media_url, max: 300)
    |> validate_format(:activity_slug, ~r/^[a-z0-9]+(?:-[a-z0-9]+)*$/)
  end

  defp sync_aliases(attrs) when is_map(attrs) do
    attrs
    |> maybe_copy(:move_id, :drill_id)
    |> maybe_copy("move_id", "drill_id")
    |> maybe_copy(:video_relpath, :media_relpath)
    |> maybe_copy("video_relpath", "media_relpath")
    |> maybe_copy(:video_url, :media_url)
    |> maybe_copy("video_url", "media_url")
    |> maybe_copy(:idol_path_id, :track_slug)
    |> maybe_copy("idol_path_id", "track_slug")
  end

  defp sync_aliases(attrs), do: attrs

  defp maybe_copy(attrs, from, to) do
    cond do
      Map.has_key?(attrs, to) -> attrs
      Map.has_key?(attrs, from) -> Map.put(attrs, to, Map.get(attrs, from))
      true -> attrs
    end
  end
end
