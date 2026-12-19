defmodule EAnyPanel.Connectors do
  @moduledoc """
  Optional “Bağla” catalog. Default core is always on (notes, messaging,
  password vault, approvals-in-messaging). Extra systems are toggled later.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Connectors.Connector

  @core_kinds ~w(notes messaging vault approvals)

  @catalog [
    %{kind: "notes", label: "Notlar", core?: true, blurb: "Kişisel notlar ve şablonlar"},
    %{kind: "messaging", label: "Mesajlaşma", core?: true, blurb: "Sohbet + onay kartları"},
    %{kind: "vault", label: "Şifre kasası", core?: true, blurb: "Yerel kasa + Vaultwarden linki"},
    %{
      kind: "approvals",
      label: "Onaylar",
      core?: true,
      blurb: "Mesaj içinde; Onaylar yedek ekran"
    },
    %{
      kind: "chatgpt",
      label: "ChatGPT",
      core?: false,
      blurb: "Masaüstü Eklentiler → MCP’ler → Streamable HTTP"
    },
    %{kind: "grok", label: "Grok", core?: false, blurb: "İleride bağlanacak"},
    %{kind: "claude", label: "Claude / Cursor", core?: false, blurb: "MCP skill — ileride"},
    %{
      kind: "agentandbot",
      label: "agentandbot",
      core?: false,
      blurb: "Execution fabric — ileride"
    },
    %{kind: "sap", label: "SAP / ERP", core?: false, blurb: "İş süreci onayları — ileride"},
    %{kind: "crm", label: "CRM", core?: false, blurb: "İleride"},
    %{kind: "bitwarden", label: "Bitwarden", core?: false, blurb: "Derin entegrasyon — ileride"},
    %{kind: "feed", label: "Akış", core?: false, blurb: "Sosyal akış — ileride aç"},
    %{kind: "match", label: "Eşleşme", core?: false, blurb: "İleride aç"}
  ]

  def catalog, do: @catalog
  def core_kinds, do: @core_kinds

  def core?(kind) when is_binary(kind), do: kind in @core_kinds

  def list_for(user_id) do
    rows =
      Repo.all(from c in Connector, where: c.user_id == ^user_id)
      |> Map.new(&{&1.kind, &1})

    Enum.map(@catalog, fn item ->
      row = Map.get(rows, item.kind)

      status =
        cond do
          item.core? -> "on"
          row -> row.status
          true -> "off"
        end

      Map.merge(item, %{status: status, id: row && row.id})
    end)
  end

  def enabled?(user_id, kind) do
    if core?(kind) do
      true
    else
      case Repo.get_by(Connector, user_id: user_id, kind: kind) do
        %{status: "on"} -> true
        %{status: "linked"} -> true
        _ -> false
      end
    end
  end

  def set_status(user_id, kind, status)
      when status in ~w(on off linked) and is_binary(kind) do
    if core?(kind) do
      {:ok, :core_always_on}
    else
      case Repo.get_by(Connector, user_id: user_id, kind: kind) do
        nil ->
          %Connector{}
          |> Connector.changeset(%{
            user_id: user_id,
            kind: kind,
            status: status,
            label: label_for(kind)
          })
          |> Repo.insert()

        row ->
          row
          |> Connector.changeset(%{status: status})
          |> Repo.update()
      end
    end
  end

  defp label_for(kind) do
    case Enum.find(@catalog, &(&1.kind == kind)) do
      %{label: label} -> label
      _ -> kind
    end
  end
end
