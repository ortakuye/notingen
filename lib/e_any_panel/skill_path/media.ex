defmodule EAnyPanel.SkillPath.Media do
  @moduledoc """
  Private mastery photos and videos. Files stay under the configured upload
  root, never under a public static folder. Paths are sanitized and checked
  against directory traversal.
  """

  alias EAnyPanel.Documents.Mirror

  @video_exts ~w(.mp4 .mov .webm .m4v)
  @photo_exts ~w(.jpg .jpeg .png .webp)
  @video_types ~w(video/mp4 video/quicktime video/webm video/x-m4v)
  @photo_types ~w(image/jpeg image/png image/webp)

  def video_exts, do: @video_exts
  def photo_exts, do: @photo_exts
  def allowed_exts, do: @video_exts ++ @photo_exts

  def max_video_bytes, do: config(:max_video_bytes, 50_000_000)
  def max_photo_bytes, do: config(:max_photo_bytes, 10_000_000)
  def max_upload_bytes, do: max(max_video_bytes(), max_photo_bytes())

  def store(user_id, submission_id, filename, bytes, opts \\ [])

  def store(user_id, submission_id, filename, bytes, opts) when is_integer(user_id) do
    store(user_id, "activity", submission_id, filename, bytes, opts)
  end

  def store(_, _, _, _, _), do: {:error, :invalid_upload}

  def store(user_id, activity_slug, submission_id, filename, bytes, opts)
      when is_integer(user_id) and is_binary(bytes) do
    content_type = opts[:content_type] || opts["content_type"]
    slug = safe_slug(activity_slug)

    with {:ok, meta} <- inspect_upload(filename, bytes, content_type) do
      rel = Path.join(["activity-submissions", slug, "#{submission_id}#{meta.ext}"])
      path = abs_path(user_id, rel)

      if is_nil(path) do
        {:error, :unsafe_path}
      else
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, bytes)
        {:ok, Map.put(meta, :relpath, rel)}
      end
    end
  end

  def store(_, _, _, _, _, _), do: {:error, :invalid_upload}

  def inspect_upload(filename, bytes, content_type \\ nil)

  def inspect_upload(filename, bytes, content_type) when is_binary(bytes) do
    ext = safe_ext(filename)
    detected = detect_kind(bytes)
    declared = declared_kind(ext, content_type)

    cond do
      bytes == "" ->
        {:error, :empty_file}

      is_nil(detected) ->
        {:error, :unsupported_type}

      ext == ".bin" ->
        {:error, :unsupported_type}

      not is_nil(declared) and declared != detected.kind ->
        {:error, :type_mismatch}

      detected.kind == :video and byte_size(bytes) > max_video_bytes() ->
        {:error, :too_large}

      detected.kind == :photo and byte_size(bytes) > max_photo_bytes() ->
        {:error, :too_large}

      not ext_matches?(ext, detected) ->
        {:error, :type_mismatch}

      true ->
        {:ok,
         %{
           kind: detected.kind,
           media_kind: if(detected.kind == :photo, do: "upload_photo", else: "upload_video"),
           ext: detected.ext,
           content_type: detected.content_type,
           byte_size: byte_size(bytes),
           original_filename: sanitize_filename(filename)
         }}
    end
  end

  def inspect_upload(_, _, _), do: {:error, :invalid_upload}

  def abs_path(user_id, rel) when is_integer(user_id) and is_binary(rel) do
    cleaned = rel |> String.replace("\\", "/") |> String.trim_leading("/")

    if cleaned == "" or String.contains?(cleaned, "..") do
      nil
    else
      Enum.find_value(candidate_roots(user_id), fn root ->
        path = Path.expand(Path.join(root, cleaned))

        if String.starts_with?(path, root <> "/") and File.exists?(path) do
          path
        else
          nil
        end
      end) || write_path(user_id, cleaned)
    end
  end

  def abs_path(_, _), do: nil

  def content_type_for(rel) when is_binary(rel) do
    case safe_ext(rel) do
      ".mp4" -> "video/mp4"
      ".m4v" -> "video/mp4"
      ".mov" -> "video/quicktime"
      ".webm" -> "video/webm"
      ".jpg" -> "image/jpeg"
      ".jpeg" -> "image/jpeg"
      ".png" -> "image/png"
      ".webp" -> "image/webp"
      _ -> "application/octet-stream"
    end
  end

  def content_type_for(_), do: "application/octet-stream"

  def photo?(rel) when is_binary(rel), do: safe_ext(rel) in @photo_exts
  def photo?(_), do: false

  def video?(rel) when is_binary(rel), do: safe_ext(rel) in @video_exts
  def video?(_), do: false

  def sanitize_filename(filename) do
    filename
    |> to_string()
    |> Path.basename()
    |> String.replace(~r/[^A-Za-z0-9._-]/, "_")
    |> String.slice(0, 80)
    |> case do
      "" -> "upload.bin"
      name -> name
    end
  end

  def user_root(user_id) when is_integer(user_id) do
    Path.join(upload_root(), "user-#{user_id}")
  end

  def safe_slug(slug) when is_binary(slug) do
    slug
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9-]/, "")
    |> case do
      "" -> "activity"
      clean -> clean
    end
  end

  def safe_slug(_), do: "activity"

  defp candidate_roots(user_id) do
    [user_root(user_id), Mirror.user_root(user_id)]
    |> Enum.map(&Path.expand/1)
    |> Enum.uniq()
  end

  defp write_path(user_id, cleaned) do
    root = Path.expand(user_root(user_id))
    path = Path.expand(Path.join(root, cleaned))

    if String.starts_with?(path, root <> "/") do
      path
    else
      nil
    end
  end

  def upload_root do
    case config(:upload_dir, nil) do
      dir when is_binary(dir) and dir != "" -> dir
      _ -> Mirror.root()
    end
  end

  defp config(key, default) do
    Application.get_env(:e_any_panel, __MODULE__, [])
    |> Keyword.get(key, default)
  end

  defp safe_ext(filename) do
    ext = filename |> to_string() |> Path.extname() |> String.downcase()
    if ext in allowed_exts(), do: ext, else: ".bin"
  end

  defp declared_kind(ext, content_type) do
    type = content_type |> to_string() |> String.downcase() |> String.trim()

    cond do
      ext in @photo_exts or type in @photo_types -> :photo
      ext in @video_exts or type in @video_types -> :video
      true -> nil
    end
  end

  defp ext_matches?(ext, %{kind: :photo}), do: ext in @photo_exts
  defp ext_matches?(ext, %{kind: :video}), do: ext in @video_exts
  defp ext_matches?(_, _), do: false

  defp detect_kind(<<0xFF, 0xD8, 0xFF, _::binary>>),
    do: %{kind: :photo, ext: ".jpg", content_type: "image/jpeg"}

  defp detect_kind(<<0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, _::binary>>),
    do: %{kind: :photo, ext: ".png", content_type: "image/png"}

  defp detect_kind(<<"RIFF", _size::binary-size(4), "WEBP", _::binary>>),
    do: %{kind: :photo, ext: ".webp", content_type: "image/webp"}

  defp detect_kind(<<0x1A, 0x45, 0xDF, 0xA3, _::binary>>),
    do: %{kind: :video, ext: ".webm", content_type: "video/webm"}

  defp detect_kind(<<_size::binary-size(4), "ftyp", brand::binary-size(4), _::binary>>) do
    brand = String.downcase(brand)

    if String.starts_with?(brand, "qt") do
      %{kind: :video, ext: ".mov", content_type: "video/quicktime"}
    else
      %{kind: :video, ext: ".mp4", content_type: "video/mp4"}
    end
  end

  defp detect_kind(_), do: nil
end
