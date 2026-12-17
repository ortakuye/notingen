defmodule EAnyPanel.DesktopReleases do
  @moduledoc """
  Authenticated Windows (Tauri) installer distribution metadata + on-disk paths.
  Binaries live under NOTINGEN_FILES_DIR/releases/windows/ — not in Git.
  """

  @windows_rel "desktop_releases/windows"

  def windows_latest do
    path = Path.join(priv_dir(), @windows_rel) |> Path.join("latest.json")

    path
    |> File.read!()
    |> Jason.decode!()
    |> normalize()
  end

  def windows_installer_path(meta \\ windows_latest()) do
    Path.join(releases_dir(), meta.filename)
  end

  def windows_ready?(meta \\ windows_latest()) do
    path = windows_installer_path(meta)
    File.regular?(path) and File.stat!(path).size > 0
  end

  def verify_sha256!(meta \\ windows_latest()) do
    path = windows_installer_path(meta)
    {:ok, content} = File.read(path)
    digest = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)

    if digest == meta.sha256 do
      :ok
    else
      {:error, {:sha256_mismatch, digest}}
    end
  end

  def releases_dir do
    base =
      System.get_env("NOTINGEN_WINDOWS_DIR") ||
        Path.join(files_dir(), "releases/windows")

    File.mkdir_p!(base)
    base
  end

  defp files_dir do
    System.get_env("NOTINGEN_FILES_DIR") ||
      Application.get_env(:e_any_panel, :notingen_files_dir) ||
      Path.expand("priv/notingen_files")
  end

  defp priv_dir do
    case :code.priv_dir(:e_any_panel) do
      path when is_list(path) -> List.to_string(path)
      _ -> Path.expand("priv")
    end
  end

  defp normalize(map) do
    %{
      version: Map.fetch!(map, "version"),
      filename: Map.fetch!(map, "filename"),
      package_id: Map.get(map, "package_id", "online.eany.notingen.desktop"),
      sha256: Map.fetch!(map, "sha256"),
      bytes: Map.get(map, "bytes"),
      released_at: Map.get(map, "released_at", ""),
      title: Map.get(map, "title", "NOTINGEN Windows"),
      notes: Map.get(map, "notes", "")
    }
  end
end
