defmodule EAnyPanel.Reminders.Reminder do
  use Ecto.Schema
  import Ecto.Changeset

  schema "reminders" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :title, :string
    field :body, EAnyPanel.Vault.EncryptedString
    field :due_at, :utc_datetime
    field :recurrence, :string, default: "none"
    field :done_at, :utc_datetime
    field :notified_at, :utc_datetime

    timestamps(type: :utc_datetime)
  end

  def changeset(reminder, attrs) do
    reminder
    |> cast(attrs, [:title, :body, :due_at, :recurrence])
    |> validate_required([:title, :due_at])
    |> validate_inclusion(:recurrence, ~w(none daily weekly monthly))
    |> validate_length(:title, max: 200)
    |> validate_length(:body, max: 10_000)
  end
end
