defmodule EAnyPanel.Notes.MdMirror do
  @moduledoc """
  Optional Markdown copies of hub notes.

  Default remains the encrypted database row. When the owner turns MD copy on,
  the same note is written as a `.md` file on the server tree and offered to
  the laptop folder the user picked. Folder contracts follow DOX `AGENTS.md`.
  Password blocks and vault secrets never enter the file.
  """

  alias EAnyPanel.{Content, Documents, Hub, HubEntry, Infra, Repo}
  alias EAnyPanel.Documents.Mirror
  alias EAnyPanel.Notes.Dox

  @folders ~w(notlar sunucular ajanlar)
  @root "notlar"

  def folders, do: @folders

  def folder_label("notlar"), do: "Genel"
  def folder_label("sunucular"), do: "Sunucu"
  def folder_label("ajanlar"), do: "Ajan"
  def folder_label(_), do: "Genel"

  def normalize_folder(folder) when folder in @folders, do: folder
  def normalize_folder(_), do: "notlar"

  def set(user_id, note_id, enabled?, folder \\ "notlar") do
    note = Hub.get!(user_id, note_id)
    folder = normalize_folder(folder)
    previous_path = relative_path(note)

    {:ok, updated} =
      note
      |> HubEntry.md_mirror_changeset(%{md_mirror: enabled?, md_folder: folder})
      |> Repo.update()

    if previous_path != relative_path(updated) do
      remove_note_file(user_id, note)
    end

    if enabled? do
      _ = sync(user_id, updated)
      {:ok, updated}
    else
      remove_note_file(user_id, updated)
      {:ok, updated}
    end
  rescue
    _ -> {:error, :mirror_failed}
  end

  def sync_if_enabled(user_id, %HubEntry{md_mirror: true} = note), do: sync(user_id, note)
  def sync_if_enabled(_user_id, _note), do: :ok

  def sync(user_id, %HubEntry{} = note) do
    note = Hub.get!(user_id, note.id)
    folder = normalize_folder(note.md_folder)
    rel = relative_path(note)
    body = note_markdown(user_id, note)

    ensure_dox_tree(user_id, folder)

    case write_file(user_id, rel, body) do
      :ok -> {:ok, note}
      :error -> {:error, :write_failed}
    end
  rescue
    _ -> {:error, :sync_failed}
  end

  def remove(user_id, %HubEntry{} = note) do
    remove_note_file(user_id, note)
    :ok
  rescue
    _ -> :ok
  end

  def laptop_payload(user_id, %HubEntry{} = note) do
    folder = normalize_folder(note.md_folder)

    files =
      dox_paths(folder)
      |> Enum.map(fn rel -> {rel, read_file(user_id, rel)} end)
      |> Enum.reject(fn {_rel, body} -> is_nil(body) end)

    files =
      if note.md_mirror do
        files ++ [{relative_path(note), note_markdown(user_id, note)}]
      else
        files
      end

    %{
      enabled: note.md_mirror == true,
      folder: folder,
      filename: Path.basename(relative_path(note)),
      files:
        Enum.map(files, fn {path, body} ->
          %{"path" => path, "body" => body || ""}
        end)
    }
  end

  def download_body(user_id, note_id) do
    note = Hub.get!(user_id, note_id)
    {Path.basename(relative_path(note)), note_markdown(user_id, note)}
  end

  def host_note(user_id, host_id) do
    find_host_note(user_id, host_tag(host_id))
  end

  def save_host_note(user_id, host_id) do
    host = Infra.get_host!(user_id, host_id)
    tag = host_tag(host.id)
    body = host_markdown(host)

    note =
      case find_host_note(user_id, tag) do
        nil ->
          {:ok, created} =
            Hub.save(user_id, nil, %{
              "kind" => "note",
              "title" => host.name,
              "body" => body,
              "status" => "open",
              "tags" => tag,
              "category" => "sunucu"
            })

          created

        existing ->
          {:ok, updated} =
            Hub.save(user_id, existing.id, %{
              "kind" => "note",
              "title" => host.name,
              "body" => body,
              "status" => existing.status || "open",
              "tags" => merge_tag(existing.tags, tag),
              "category" => "sunucu"
            })

          updated
      end

    set(user_id, note.id, true, "sunucular")
  end

  def relative_path(%HubEntry{} = note) do
    folder = normalize_folder(note.md_folder)
    Path.join([@root | folder_parts(folder)] ++ [filename(note)])
  end

  def note_markdown(user_id, %HubEntry{} = note) do
    blocks = Content.list_blocks(user_id, note.id)

    body =
      cond do
        Enum.any?(blocks, &secret_block?/1) ->
          Content.page_markdown(user_id, note.id)

        blocks == [] ->
          plaintext_body(note.body)

        true ->
          Content.page_markdown(user_id, note.id)
      end

    trimmed = String.trim(body || "")
    title = note.title || "Not"

    if String.starts_with?(trimmed, "#") do
      trimmed <> "\n"
    else
      """
      # #{title}

      #{trimmed}
      """
      |> String.trim()
      |> Kernel.<>("\n")
    end
  end

  defp secret_block?(block) do
    block.type == "password" or block.shareable == false
  end

  defp plaintext_body(body) when is_binary(body) do
    if String.valid?(body), do: body, else: ""
  end

  defp plaintext_body(_), do: ""

  defp host_markdown(host) do
    ssh = Infra.ssh_command(host)
    notes = host.notes || ""

    """
    # #{host.name}

    ## Purpose
    Sunucu bağlantı notu. Kaynak kayıt NOTINGEN Sunucular sayfasındadır.

    ## Ownership
    - Owner: İlker
    - Path: `notlar/sunucular`

    ## Local Contracts
    - SSH host, kullanıcı ve port yazılabilir
    - Şifre, anahtar ve vault değeri bu dosyada yoktur
    - Şifreler: NOTINGEN Şifreler veya Vaultwarden

    ## Bağlantı
    - Sağlayıcı: #{host.provider || "—"}
    - Host: #{host.ssh_host || host.hostname || "—"}
    - Kullanıcı: #{host.ssh_user || "—"}
    - Port: #{host.ssh_port || 22}
    - SSH: `#{ssh}`

    ## Notlar
    #{notes}

    ## Work Guidance
    - Bağlanmadan önce bu dosyayı ve `notlar/AGENTS.md` sözleşmesini oku
    - Sırları sohbete veya ajana yapıştırma
    """
    |> String.trim()
    |> Kernel.<>("\n")
  end

  defp filename(%HubEntry{} = note) do
    title = note.title |> to_string() |> String.trim() |> String.downcase()

    if title in ["agents", "agents.md"] do
      Dox.agents_filename()
    else
      Documents.slugify(note.title || "not") <> "-#{note.id}.md"
    end
  end

  defp folder_parts("notlar"), do: []
  defp folder_parts(folder), do: [folder]

  defp dox_paths(folder) do
    paths = [Path.join(@root, Dox.agents_filename())]

    if folder == "notlar" do
      paths
    else
      paths ++ [Path.join([@root, folder, Dox.agents_filename()])]
    end
  end

  defp ensure_dox_tree(user_id, folder) do
    Enum.each(dox_paths(folder), fn rel ->
      unless file_exists?(user_id, rel) do
        write_file(user_id, rel, dox_body(user_id, rel))
      end
    end)

    refresh_child_index(user_id, Path.join(@root, Dox.agents_filename()))
    :ok
  end

  defp dox_body(user_id, rel) do
    dir = Path.dirname(rel)
    folder = Path.basename(dir)

    {title, purpose, path} =
      case folder do
        "sunucular" ->
          {"Sunucular", "Sunucu bağlantı notları. SSH hedefi yazılır; şifre ve anahtar yazılmaz.",
           "notlar/sunucular"}

        "ajanlar" ->
          {"Ajanlar",
           "Ajanlara verilen çalışma notları. AGENTS.md günlük değildir; iş notları ayrı dosyadır.",
           "notlar/ajanlar"}

        _ ->
          {"Notlar",
           "İsteğe bağlı Markdown kopyaları. Kaynak kayıt hub notudur; MD kopyası kullanıcı tercihidir.",
           "notlar"}
      end

    Dox.template(%{
      title: title,
      purpose: purpose,
      owner: "İlker",
      path: path,
      child_index: child_index(user_id, dir)
    })
    |> String.replace("## Work Guidance", folder_contracts(folder) <> "\n## Work Guidance")
  end

  defp folder_contracts("sunucular") do
    """
    - SSH host, kullanıcı ve port yazılabilir
    - Şifre, anahtar ve vault değeri bu klasörde yoktur
    - Bağlantı notu `## Purpose` / `## Local Contracts` başlıklarını taşır
    """
  end

  defp folder_contracts("ajanlar") do
    """
    - Bu klasör ajanlara verilen iş notları içindir; `AGENTS.md` günlük değildir
    - Sır, parola ve müşteri verisi yazılmaz
    - Düzenlemeden önce bu dosya ve üst `notlar/AGENTS.md` okunur
    """
  end

  defp folder_contracts(_) do
    """
    - MD kopyası varsayılan kapalıdır; kullanıcı açınca bu ağaç yazılır
    - Kaynak kayıt hub notudur; `.md` kopyadır
    - Şifre bloğu ve vault değeri yazılmaz
    """
  end

  defp refresh_child_index(user_id, rel) do
    case read_file(user_id, rel) do
      body when is_binary(body) ->
        if String.contains?(body, "Closer DOX wins") and
             String.contains?(body, "## Child DOX Index") do
          index = child_index(user_id, Path.dirname(rel))

          updated =
            Regex.replace(
              ~r/## Child DOX Index\n.*\z/s,
              body,
              "## Child DOX Index\n#{index}\n"
            )

          write_file(user_id, rel, updated)
        end

      _ ->
        :ok
    end
  end

  defp child_index(user_id, dir) do
    root = Mirror.user_root(user_id) |> Path.join(dir)

    children =
      if File.dir?(root) do
        root
        |> File.ls!()
        |> Enum.filter(&File.dir?(Path.join(root, &1)))
        |> Enum.sort()
      else
        []
      end

    case children do
      [] -> "- (none)"
      names -> Enum.map_join(names, "\n", &"- `#{&1}/` — (AGENTS.md)")
    end
  end

  defp remove_note_file(user_id, note) do
    rel = relative_path(note)

    unless Path.basename(rel) == Dox.agents_filename() do
      Mirror.delete(user_id, rel)
    end

    :ok
  end

  defp write_file(user_id, rel, body) do
    case Mirror.write(user_id, rel, body) do
      :ok -> :ok
      :error -> :error
    end
  end

  defp read_file(user_id, rel) do
    path = Mirror.safe_join!(user_id, rel)

    if File.exists?(path) do
      File.read!(path)
    else
      nil
    end
  rescue
    _ -> nil
  end

  defp file_exists?(user_id, rel) do
    user_id
    |> Mirror.safe_join!(rel)
    |> File.exists?()
  rescue
    _ -> false
  end

  defp host_tag(host_id), do: "sunucu-#{host_id}"

  defp find_host_note(user_id, tag) do
    user_id
    |> Hub.list("note", "", "")
    |> Enum.find(fn note ->
      note.tags
      |> to_string()
      |> String.split(~r/[\s,]+/, trim: true)
      |> Enum.member?(tag)
    end)
  end

  defp merge_tag(tags, tag) do
    parts =
      tags
      |> to_string()
      |> String.split(~r/[\s,]+/, trim: true)

    if tag in parts, do: Enum.join(parts, " "), else: Enum.join(parts ++ [tag], " ")
  end
end
