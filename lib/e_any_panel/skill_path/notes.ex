defmodule EAnyPanel.SkillPath.Notes do
  @moduledoc """
  Master data and training motion live as private hub notes tagged `gelisim`.
  Home notes list hides these so the default chrome stays clean.
  """

  alias EAnyPanel.Hub

  @tag "gelisim"

  def tag, do: @tag

  def hidden_from_home?(%{tags: tags}) when is_binary(tags) do
    tags
    |> String.split(~r/[,#]+/, trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.any?(&(&1 == @tag or String.starts_with?(&1, @tag <> "-")))
  end

  def hidden_from_home?(_), do: false

  def upsert(user_id, note_id, title, body, extra_tags) do
    tags = Enum.join([@tag | List.wrap(extra_tags)], ", ")

    attrs = %{
      "kind" => "note",
      "title" => String.slice(title, 0, 250),
      "body" => body,
      "status" => "open",
      "tags" => tags,
      "category" => "gelisim"
    }

    case note_id do
      id when is_integer(id) ->
        case Hub.save(user_id, id, attrs) do
          {:error, :not_found} -> Hub.save(user_id, nil, attrs)
          other -> other
        end

      _ ->
        Hub.save(user_id, nil, attrs)
    end
  end

  def create_log_note(user_id, title, body) do
    upsert(user_id, nil, title, body, ["gelisim-kayit"])
  end
end
