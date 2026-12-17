defmodule EAnyPanel.VaultRequests.ApprovalPin do
  @moduledoc """
  Re-auth PIN for NOTINGEN vault approvals (WebAuthn can replace later).
  PIN hash only — never logged.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias EAnyPanel.Repo

  schema "approval_pins" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :pin_hash, :string
    field :pin, :string, virtual: true

    timestamps(type: :utc_datetime)
  end

  def changeset(row, attrs) do
    row
    |> cast(attrs, [:pin])
    |> validate_required([:pin])
    |> validate_length(:pin, min: 4, max: 12)
    |> put_pin_hash()
  end

  def set(user_id, pin) do
    case Repo.get_by(__MODULE__, user_id: user_id) do
      nil -> %__MODULE__{user_id: user_id}
      row -> row
    end
    |> changeset(%{pin: pin})
    |> Repo.insert_or_update()
  end

  def configured?(user_id), do: not is_nil(Repo.get_by(__MODULE__, user_id: user_id))

  def verify(user_id, pin) when is_binary(pin) do
    case Repo.get_by(__MODULE__, user_id: user_id) do
      nil ->
        # First-time: set PIN on first successful approve attempt if 4+ digits
        if String.length(pin) >= 4 do
          case set(user_id, pin) do
            {:ok, _} -> :ok
            _ -> {:error, :pin_invalid}
          end
        else
          {:error, :pin_required}
        end

      row ->
        if Argon2.verify_pass(pin, row.pin_hash), do: :ok, else: {:error, :pin_invalid}
    end
  end

  def verify(_, _), do: {:error, :pin_required}

  defp put_pin_hash(changeset) do
    case get_change(changeset, :pin) do
      nil -> changeset
      pin -> put_change(changeset, :pin_hash, Argon2.hash_pwd_salt(pin))
    end
  end
end
