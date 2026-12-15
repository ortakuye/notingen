defmodule EAnyPanel.Notes.Storage do
  @moduledoc """
  Pluggable storage targets for Markdown notes.

  First-class: desktop, mobile, server, github.
  Stubs (Later): gdrive, onedrive.
  """

  @type target :: String.t()
  @type note :: map()
  @type meta :: map()

  @callback id() :: target()
  @callback label() :: String.t()
  @callback available?() :: boolean()
  @callback read(user_id :: integer(), note :: note(), meta :: meta()) ::
              {:ok, String.t()} | {:error, term()}
  @callback write(user_id :: integer(), note :: note(), body :: String.t(), meta :: meta()) ::
              {:ok, note()} | {:error, term()}
  @callback delete(user_id :: integer(), note :: note(), meta :: meta()) ::
              :ok | {:error, term()}

  @targets ~w(desktop mobile server github gdrive onedrive)

  def targets, do: @targets

  def first_class, do: ~w(desktop mobile server github)

  def later, do: ~w(gdrive onedrive)

  def label("desktop"), do: "Bilgisayarım"
  def label("mobile"), do: "Telefonum"
  def label("server"), do: "NOTINGEN Sunucum"
  def label("github"), do: "GitHub"
  def label("gdrive"), do: "Google Drive"
  def label("onedrive"), do: "OneDrive"
  def label(other), do: other

  def enabled?("gdrive"), do: false
  def enabled?("onedrive"), do: false
  def enabled?(t) when t in ~w(desktop mobile server github), do: true
  def enabled?(_), do: false

  def adapter!("server"), do: EAnyPanel.Notes.Storage.Server
  def adapter!("github"), do: EAnyPanel.Notes.Storage.GitHub
  def adapter!("desktop"), do: EAnyPanel.Notes.Storage.Desktop
  def adapter!("mobile"), do: EAnyPanel.Notes.Storage.Mobile
  def adapter!("gdrive"), do: EAnyPanel.Notes.Storage.Stub
  def adapter!("onedrive"), do: EAnyPanel.Notes.Storage.Stub
  def adapter!(other), do: raise(ArgumentError, "unknown storage target: #{other}")

  def normalize_targets(list) when is_list(list) do
    list
    |> Enum.map(&to_string/1)
    |> Enum.filter(&(&1 in @targets))
    |> Enum.uniq()
  end

  def normalize_targets(_), do: ["server"]

  def server_selected?(targets), do: "server" in normalize_targets(targets)
end
