defmodule EAnyPanel.Documents.Document do
  use Ecto.Schema
  import Ecto.Changeset

  schema "file_documents" do
    belongs_to :user, EAnyPanel.Accounts.User
    field :kind, :string
    field :title, :string
    field :folder, :string, default: ""
    field :slug, :string
    field :body, EAnyPanel.Vault.EncryptedString
    field :relative_path, :string
    field :content_sha256, :string

    timestamps(type: :utc_datetime)
  end

  def changeset(document, attrs) do
    document
    |> cast(attrs, [:kind, :title, :folder, :body])
    |> validate_required([:kind, :title])
    |> validate_inclusion(:kind, ~w(markdown tsv))
    |> validate_length(:title, max: 200)
    |> validate_length(:folder, max: 200)
    |> validate_length(:body, max: 200_000)
    |> update_change(:folder, &normalize_folder/1)
    |> update_change(:title, &String.trim/1)
  end

  defp normalize_folder(nil), do: ""

  defp normalize_folder(folder) do
    folder
    |> String.trim()
    |> String.trim("/")
    |> String.replace("\\", "/")
  end
end
