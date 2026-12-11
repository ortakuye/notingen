defmodule EAnyPanel.PersonalPasswords do
  @moduledoc "Owner-scoped saved passwords. Secret fields stay Cloak-encrypted."

  import Ecto.Query
  alias EAnyPanel.{PersonalPassword, Repo}

  def list(user_id) do
    Repo.all(
      from p in PersonalPassword,
        where: p.user_id == ^user_id,
        order_by: [asc: p.title, desc: p.id]
    )
  end

  def get(user_id, id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> Repo.get_by(PersonalPassword, id: int, user_id: user_id)
      _ -> nil
    end
  end

  def create(user_id, attrs) do
    %PersonalPassword{user_id: user_id}
    |> PersonalPassword.changeset(attrs)
    |> Repo.insert()
  end

  def delete(user_id, id) do
    case get(user_id, id) do
      nil -> {:error, :not_found}
      record -> Repo.delete(record)
    end
  end
end
