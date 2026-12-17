defmodule EAnyPanel.TestWizards.StepResult do
  use Ecto.Schema
  import Ecto.Changeset

  schema "test_wizard_step_results" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :wizard_version, :string
    field :step_id, :string
    field :outcome, :string, default: "pending"
    field :note, :string, default: ""

    timestamps(type: :utc_datetime)
  end

  def changeset(result, attrs) do
    result
    |> cast(attrs, [:user_id, :wizard_version, :step_id, :outcome, :note])
    |> validate_required([:user_id, :wizard_version, :step_id, :outcome])
    |> validate_inclusion(:outcome, ~w(pending pass fail))
    |> validate_length(:note, max: 500)
    |> unique_constraint([:user_id, :wizard_version, :step_id])
  end
end
