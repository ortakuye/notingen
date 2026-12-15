defmodule EAnyPanel.Notes.Storage.GitHub do
  @moduledoc """
  Save/read Markdown via GitHub Contents API.

  Token never logged. Uses Req.
  """
  @behaviour EAnyPanel.Notes.Storage

  alias EAnyPanel.Notes.StorageSettings

  def id, do: "github"
  def label, do: "GitHub"
  def available?, do: true

  def read(user_id, note, meta) do
    case fetch_with_sha(user_id, note, meta) do
      {:ok, content, _sha} -> {:ok, content}
      other -> other
    end
  end

  def fetch_with_sha(user_id, note, meta \\ %{}) do
    with {:ok, settings} <- settings(user_id),
         {:ok, {owner, repo, path}} <- locate(note, settings),
         {:ok, token} <- token(settings) do
      url = "https://api.github.com/repos/#{owner}/#{repo}/contents/#{path}"

      case Req.get(url,
             headers: headers(token),
             params: [ref: branch(settings, meta)]
           ) do
        {:ok, %{status: 200, body: %{"content" => b64, "encoding" => "base64"} = body}} ->
          content =
            b64
            |> String.replace(~r/\s/, "")
            |> Base.decode64!()

          {:ok, content, Map.get(body, "sha")}

        {:ok, %{status: 404}} ->
          {:error, :not_found}

        {:ok, %{status: status, body: body}} ->
          {:error, {:github, status, summarize(body)}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  def write(user_id, note, body, meta) do
    with {:ok, settings} <- settings(user_id),
         {:ok, {owner, repo, path}} <- locate(note, settings),
         {:ok, token} <- token(settings) do
      sha = Map.get(note, :github_sha) || Map.get(note, "github_sha") || meta["sha"]

      message =
        meta["commit_message"] ||
          "NOTINGEN: #{Map.get(note, :title) || Map.get(note, "title") || path}"

      payload =
        %{
          message: message,
          content: Base.encode64(body || ""),
          branch: branch(settings, meta)
        }
        |> then(fn p -> if sha, do: Map.put(p, :sha, sha), else: p end)

      url = "https://api.github.com/repos/#{owner}/#{repo}/contents/#{path}"

      case Req.put(url, json: payload, headers: headers(token)) do
        {:ok, %{status: status, body: resp}} when status in [200, 201] ->
          new_sha = get_in(resp, ["content", "sha"])

          updated =
            note
            |> Map.put(:github_owner, owner)
            |> Map.put(:github_repo, repo)
            |> Map.put(:github_path, path)
            |> Map.put(:github_sha, new_sha)

          {:ok, updated}

        {:ok, %{status: 409, body: body}} ->
          {:error, {:conflict, summarize(body)}}

        {:ok, %{status: status, body: body}} ->
          {:error, {:github, status, summarize(body)}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  def delete(user_id, note, meta) do
    with {:ok, settings} <- settings(user_id),
         {:ok, {owner, repo, path}} <- locate(note, settings),
         {:ok, token} <- token(settings) do
      sha = Map.get(note, :github_sha) || Map.get(note, "github_sha") || meta["sha"]

      if is_nil(sha) do
        {:error, :missing_sha}
      else
        url = "https://api.github.com/repos/#{owner}/#{repo}/contents/#{path}"

        case Req.delete(url,
               json: %{
                 message: "NOTINGEN: delete #{path}",
                 sha: sha,
                 branch: branch(settings, meta)
               },
               headers: headers(token)
             ) do
          {:ok, %{status: status}} when status in [200, 204] -> :ok
          {:ok, %{status: status, body: body}} -> {:error, {:github, status, summarize(body)}}
          {:error, reason} -> {:error, reason}
        end
      end
    end
  end

  defp settings(user_id) do
    case EAnyPanel.Notes.get_settings(user_id) do
      %StorageSettings{} = s -> {:ok, s}
      _ -> {:error, :settings_missing}
    end
  end

  defp token(%StorageSettings{github_token: token}) when is_binary(token) and token != "",
    do: {:ok, token}

  defp token(_), do: {:error, :github_token_missing}

  defp locate(note, settings) do
    owner =
      Map.get(note, :github_owner) || Map.get(note, "github_owner") ||
        settings.github_default_owner

    repo =
      Map.get(note, :github_repo) || Map.get(note, "github_repo") || settings.github_default_repo

    path =
      Map.get(note, :github_path) || Map.get(note, "github_path") ||
        default_path(note, settings)

    cond do
      is_nil(owner) or owner == "" or is_nil(repo) or repo == "" ->
        {:error, :github_repo_missing}

      is_nil(path) or path == "" ->
        {:error, :github_path_missing}

      true ->
        {:ok, {owner, repo, String.trim_leading(path, "/")}}
    end
  end

  defp default_path(note, settings) do
    root = settings.github_notes_root || "Notlar"
    folder = Map.get(note, :folder_path) || Map.get(note, "folder_path") || ""
    filename = Map.get(note, :filename) || Map.get(note, "filename") || "note.md"
    Path.join([root | String.split(folder, "/", trim: true)] ++ [filename])
  end

  defp branch(settings, meta),
    do: meta["branch"] || settings.github_default_branch || "main"

  defp headers(token) do
    [
      {"authorization", "Bearer #{token}"},
      {"accept", "application/vnd.github+json"},
      {"x-github-api-version", "2022-11-28"},
      {"user-agent", "NOTINGEN"}
    ]
  end

  defp summarize(body) when is_map(body), do: Map.get(body, "message") || "github_error"
  defp summarize(_), do: "github_error"
end
