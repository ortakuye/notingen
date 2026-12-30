defmodule EAnyPanel.Blog.Media do
  @moduledoc """
  Note attachments for blogs. Files stay under NOTINGEN_FILES_DIR, never in
  priv/static. Public bytes are served only while the parent note is published.
  Photos are stored with location metadata removed.
  """

  import Ecto.Query
  alias EAnyPanel.Blog.NoteMedia
  alias EAnyPanel.Documents.Mirror
  alias EAnyPanel.Repo
  alias EAnyPanel.SkillPath.Media, as: SkillMedia

  @file_exts ~w(.pdf .txt .md)
  @max_audio 20_000_000
  @max_file 20_000_000
  @max_per_user_bytes 500_000_000
  @max_per_note 24

  def max_audio_bytes, do: @max_audio
  def max_file_bytes, do: @max_file
  def max_photo_bytes, do: SkillMedia.max_photo_bytes()
  def max_video_bytes, do: SkillMedia.max_video_bytes()
  def max_per_user_bytes, do: @max_per_user_bytes
  def max_per_note, do: @max_per_note

  def limits_text do
    "Fotoğraf JPEG/PNG/WebP, en fazla #{div(max_photo_bytes(), 1_000_000)} MB. " <>
      "Video MP4/MOV/WebM, en fazla #{div(max_video_bytes(), 1_000_000)} MB. " <>
      "Ses MP3/M4A/WAV/OGG, en fazla #{div(@max_audio, 1_000_000)} MB. " <>
      "Dosya PDF/TXT/MD, en fazla #{div(@max_file, 1_000_000)} MB. " <>
      "Dönüştürme yok: iPhone için H.264/AAC MP4 kullanın."
  end

  def list_for_note(user_id, note_id) do
    Repo.all(
      from m in NoteMedia,
        where: m.user_id == ^user_id and m.hub_entry_id == ^note_id,
        order_by: [asc: m.position, asc: m.id]
    )
  end

  def used_bytes(user_id) do
    Repo.one(
      from m in NoteMedia, where: m.user_id == ^user_id, select: coalesce(sum(m.byte_size), 0)
    ) ||
      0
  end

  def store(user_id, note_id, filename, bytes, opts \\ [])

  def store(user_id, note_id, filename, bytes, opts)
      when is_integer(user_id) and is_integer(note_id) and is_binary(bytes) do
    content_type = opts[:content_type] || opts["content_type"]

    with :ok <- note_owned(user_id, note_id),
         :ok <- note_capacity(user_id, note_id),
         {:ok, meta} <- inspect_upload(filename, bytes, content_type),
         :ok <- quota(user_id, meta.byte_size) do
      clean = scrub(meta, bytes)
      token = random_token()
      rel = Path.join(["blog-media", "#{token}#{meta.ext}"])
      path = write_path(user_id, rel)

      if is_nil(path) do
        {:error, :unsafe_path}
      else
        File.mkdir_p!(Path.dirname(path))
        File.write!(path, clean)
        position = next_position(user_id, note_id)

        %NoteMedia{}
        |> NoteMedia.changeset(%{
          user_id: user_id,
          hub_entry_id: note_id,
          token: token,
          kind: meta.kind,
          content_type: meta.content_type,
          byte_size: byte_size(clean),
          relpath: rel,
          original_filename: meta.original_filename,
          alt: opts[:alt] || "",
          caption: opts[:caption] || "",
          position: position
        })
        |> Repo.insert()
      end
    end
  end

  def store(_, _, _, _, _), do: {:error, :invalid_upload}

  def update_meta(user_id, media_id, attrs) do
    case Repo.get_by(NoteMedia, id: media_id, user_id: user_id) do
      nil ->
        {:error, :not_found}

      media ->
        media
        |> NoteMedia.changeset(%{
          alt: Map.get(attrs, "alt", media.alt),
          caption: Map.get(attrs, "caption", media.caption)
        })
        |> Repo.update()
    end
  end

  def delete(user_id, media_id) do
    case Repo.get_by(NoteMedia, id: media_id, user_id: user_id) do
      nil ->
        {:error, :not_found}

      media ->
        _ = File.rm(abs_path(user_id, media.relpath) || "")
        Repo.delete(media)
    end
  end

  def get_by_token(token) when is_binary(token) do
    Repo.get_by(NoteMedia, token: token)
  end

  def get_by_token(_), do: nil

  def abs_path(user_id, rel) when is_integer(user_id) and is_binary(rel) do
    cleaned = rel |> String.replace("\\", "/") |> String.trim_leading("/")

    if cleaned == "" or String.contains?(cleaned, "..") do
      nil
    else
      root = Path.expand(SkillMedia.user_root(user_id))
      path = Path.expand(Path.join(root, cleaned))

      if String.starts_with?(path, root <> "/") and File.exists?(path), do: path, else: nil
    end
  end

  def abs_path(_, _), do: nil

  def public_bytes(%NoteMedia{} = media) do
    case abs_path(media.user_id, media.relpath) do
      nil -> {:error, :not_found}
      path -> {:ok, path, media.content_type}
    end
  end

  def inspect_upload(filename, bytes, content_type \\ nil)

  def inspect_upload(filename, bytes, content_type) when is_binary(bytes) do
    cond do
      bytes == "" ->
        {:error, :empty_file}

      skill = skill_meta(filename, bytes, content_type) ->
        skill

      audio = detect_audio(bytes) ->
        finish_other(filename, bytes, audio, @max_audio)

      file = detect_file(filename, bytes) ->
        finish_other(filename, bytes, file, @max_file)

      true ->
        {:error, :unsupported_type}
    end
  end

  def inspect_upload(_, _, _), do: {:error, :invalid_upload}

  def safe_content_type(type) when is_binary(type) do
    allowed = ~w(
      image/jpeg image/png image/webp
      video/mp4 video/quicktime video/webm
      audio/mpeg audio/mp4 audio/wav audio/ogg
      application/pdf text/plain text/markdown
    )

    if type in allowed, do: type, else: "application/octet-stream"
  end

  def safe_content_type(_), do: "application/octet-stream"

  defp skill_meta(filename, bytes, content_type) do
    case SkillMedia.inspect_upload(filename, bytes, content_type) do
      {:ok, meta} ->
        {:ok,
         %{
           kind: if(meta.kind == :photo, do: "photo", else: "video"),
           ext: meta.ext,
           content_type: meta.content_type,
           byte_size: meta.byte_size,
           original_filename: meta.original_filename
         }}

      {:error, :too_large} ->
        {:error, :too_large}

      _ ->
        nil
    end
  end

  defp finish_other(filename, bytes, detected, max) do
    if byte_size(bytes) > max do
      {:error, :too_large}
    else
      {:ok,
       %{
         kind: detected.kind,
         ext: detected.ext,
         content_type: detected.content_type,
         byte_size: byte_size(bytes),
         original_filename: SkillMedia.sanitize_filename(filename)
       }}
    end
  end

  defp detect_audio(<<"ID3", _::binary>>),
    do: %{kind: "audio", ext: ".mp3", content_type: "audio/mpeg"}

  defp detect_audio(<<0xFF, b, _::binary>>) when b in [0xFB, 0xF3, 0xF2],
    do: %{kind: "audio", ext: ".mp3", content_type: "audio/mpeg"}

  defp detect_audio(<<"RIFF", _::binary-size(4), "WAVE", _::binary>>),
    do: %{kind: "audio", ext: ".wav", content_type: "audio/wav"}

  defp detect_audio(<<"OggS", _::binary>>),
    do: %{kind: "audio", ext: ".ogg", content_type: "audio/ogg"}

  defp detect_audio(<<_size::binary-size(4), "ftyp", brand::binary-size(4), _::binary>>) do
    if String.downcase(brand) in ["m4a ", "m4a", "mp42"] do
      %{kind: "audio", ext: ".m4a", content_type: "audio/mp4"}
    else
      nil
    end
  end

  defp detect_audio(_), do: nil

  defp detect_file(filename, <<"%PDF", _::binary>>) do
    if ext(filename) in [".pdf", ""] do
      %{kind: "file", ext: ".pdf", content_type: "application/pdf"}
    end
  end

  defp detect_file(filename, bytes) do
    ext = ext(filename)

    if ext in @file_exts and String.valid?(bytes) and not looks_like_markup?(bytes) do
      type = if ext == ".md", do: "text/markdown", else: "text/plain"
      %{kind: "file", ext: ext, content_type: type}
    end
  end

  defp looks_like_markup?(bytes) do
    head = bytes |> String.slice(0, 200) |> String.downcase()

    String.contains?(head, "<html") or String.contains?(head, "<svg") or
      String.contains?(head, "<script")
  end

  def strip_for_public(meta, bytes), do: scrub(meta, bytes)

  def write_public_path(user_id, rel), do: write_path(user_id, rel)

  defp scrub(%{kind: "photo", content_type: "image/jpeg"}, bytes), do: strip_jpeg(bytes)
  defp scrub(%{kind: "photo", content_type: "image/png"}, bytes), do: strip_png(bytes)
  defp scrub(%{kind: "photo", content_type: "image/webp"}, bytes), do: strip_webp(bytes)
  defp scrub(_, bytes), do: bytes

  def strip_jpeg(<<0xFF, 0xD8, rest::binary>>), do: <<0xFF, 0xD8>> <> strip_jpeg_segments(rest)
  def strip_jpeg(bytes), do: bytes

  defp strip_jpeg_segments(<<0xFF, marker, rest::binary>>)
       when marker in [0xE1, 0xE2, 0xED, 0xFE] do
    case rest do
      <<len::16, tail::binary>> when len >= 2 ->
        skip = len - 2
        <<_::binary-size(skip), next::binary>> = tail
        strip_jpeg_segments(next)

      _ ->
        <<0xFF, marker, rest::binary>>
    end
  end

  defp strip_jpeg_segments(<<0xFF, 0xDA, rest::binary>>), do: <<0xFF, 0xDA, rest::binary>>

  defp strip_jpeg_segments(<<0xFF, marker, rest::binary>>)
       when marker >= 0xE0 and marker <= 0xEF do
    case rest do
      <<len::16, tail::binary>> when len >= 2 ->
        skip = len - 2
        <<payload::binary-size(skip), next::binary>> = tail
        <<0xFF, marker, len::16, payload::binary>> <> strip_jpeg_segments(next)

      _ ->
        <<0xFF, marker, rest::binary>>
    end
  end

  defp strip_jpeg_segments(other), do: other

  def strip_png(<<sig::binary-size(8), rest::binary>>) do
    sig <> strip_png_chunks(rest)
  end

  def strip_png(bytes), do: bytes

  defp strip_png_chunks(
         <<len::32, type::binary-size(4), data::binary-size(len), _crc::32, rest::binary>>
       ) do
    chunk =
      if type in ["eXIf", "tEXt", "zTXt", "iTXt"] do
        <<>>
      else
        crc = :erlang.crc32(<<type::binary, data::binary>>)
        <<len::32, type::binary, data::binary, crc::32>>
      end

    chunk <> strip_png_chunks(rest)
  end

  defp strip_png_chunks(rest), do: rest

  def strip_webp(<<"RIFF", _size::little-32, "WEBP", rest::binary>>) do
    cleaned = strip_webp_chunks(rest)
    new_size = 4 + byte_size(cleaned)
    <<"RIFF", new_size::little-32, "WEBP", cleaned::binary>>
  end

  def strip_webp(bytes), do: bytes

  defp strip_webp_chunks(
         <<type::binary-size(4), len::little-32, data::binary-size(len), rest::binary>>
       ) do
    pad = if rem(len, 2) == 1, do: 1, else: 0
    <<_pad::binary-size(pad), next::binary>> = rest

    chunk =
      if type in ["EXIF", "XMP "] do
        <<>>
      else
        padding = if pad == 1, do: <<0>>, else: <<>>
        <<type::binary, len::little-32, data::binary, padding::binary>>
      end

    chunk <> strip_webp_chunks(next)
  end

  defp strip_webp_chunks(rest), do: rest

  defp quota(user_id, extra) do
    if used_bytes(user_id) + extra > @max_per_user_bytes, do: {:error, :quota}, else: :ok
  end

  defp note_capacity(user_id, note_id) do
    count =
      Repo.aggregate(
        from(m in NoteMedia, where: m.user_id == ^user_id and m.hub_entry_id == ^note_id),
        :count
      )

    if count >= @max_per_note, do: {:error, :too_many}, else: :ok
  end

  defp note_owned(user_id, note_id) do
    case EAnyPanel.Hub.get(user_id, note_id) do
      nil -> {:error, :not_found}
      _ -> :ok
    end
  end

  defp next_position(user_id, note_id) do
    (Repo.one(
       from m in NoteMedia,
         where: m.user_id == ^user_id and m.hub_entry_id == ^note_id,
         select: max(m.position)
     ) || -1) + 1
  end

  defp write_path(user_id, rel) do
    root = Path.expand(SkillMedia.user_root(user_id))
    path = Path.expand(Path.join(root, rel))
    if String.starts_with?(path, root <> "/"), do: path, else: nil
  end

  defp random_token do
    :crypto.strong_rand_bytes(18) |> Base.url_encode64(padding: false)
  end

  defp ext(filename) do
    filename |> to_string() |> Path.extname() |> String.downcase()
  end

  def upload_root, do: Mirror.root()
end
