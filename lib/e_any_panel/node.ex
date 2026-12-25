defmodule EAnyPanel.Node do
  @moduledoc """
  Runtime identity and module isolation for this NOTINGEN process.

  Defaults keep existing full installs unchanged. Isolated or modular
  nodes advertise only the modules they serve. Per-user routes can send
  a module to a company laptop or private server.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Node.ModuleRoute

  @modes ~w(full isolated modular)
  @placements ~w(local remote)

  @catalog [
    %{
      id: "all",
      label: "Tüm Uygulamalar",
      path: "/admin/notingen",
      blurb: "Notlar ve tüm çekirdek ekranlar"
    },
    %{
      id: "notes",
      label: "Notlar",
      path: "/admin/notingen",
      blurb: "Not makinesi ve kişisel kayıtlar"
    },
    %{
      id: "onay",
      label: "Şirket Onay",
      path: "/admin/approvals",
      blurb: "Onay kartları, misafir imza, ERP kapısı"
    },
    %{
      id: "messages",
      label: "Mesajlar",
      path: "/admin/messages",
      blurb: "Sohbet ve onay kartı iletisi"
    },
    %{
      id: "passwords",
      label: "Şifreler",
      path: "/admin/passwords",
      blurb: "Kişisel kasa listesi"
    },
    %{
      id: "activities",
      label: "Bugün",
      path: "/admin/notingen/isler",
      blurb: "İş, ticket ve dakika"
    }
  ]

  @aliases %{
    "approval" => "onay",
    "approvals" => "onay",
    "sirket_onay" => "onay",
    "sirket-onay" => "onay",
    "note" => "notes",
    "notlar" => "notes",
    "message" => "messages",
    "mesajlar" => "messages",
    "password" => "passwords",
    "sifreler" => "passwords",
    "activity" => "activities",
    "bugun" => "activities",
    "isler" => "activities"
  }

  def modes, do: @modes
  def placements, do: @placements
  def catalog, do: @catalog

  def module_ids, do: Enum.map(@catalog, & &1.id)

  def known_module?(id) when is_binary(id), do: id in module_ids()
  def known_module?(_), do: false

  def config do
    Application.get_env(:e_any_panel, __MODULE__, [])
  end

  def name do
    config()
    |> Keyword.get(:name, "NOTINGEN")
    |> to_string()
    |> String.trim()
    |> case do
      "" -> "NOTINGEN"
      value -> String.slice(value, 0, 80)
    end
  end

  def deployment_mode do
    config()
    |> Keyword.get(:deployment_mode, "full")
    |> normalize_mode()
  end

  def full_mode?, do: deployment_mode() == "full"

  def enabled_modules do
    if full_mode?() do
      isolatable_ids()
    else
      configured = Keyword.get(config(), :enabled_modules, ["all"])
      parsed = parse_modules(configured)

      if parsed == [] or "all" in parsed do
        isolatable_ids()
      else
        parsed
      end
    end
  end

  def module_enabled?(id) when is_binary(id) do
    id = canonical_module(id)

    cond do
      id in [nil, ""] -> false
      id == "all" -> full_mode?() or enabled_modules() == isolatable_ids()
      true -> id in enabled_modules()
    end
  end

  def module_enabled?(_), do: false

  def mode_label do
    if full_mode?() or enabled_modules() == isolatable_ids() do
      "Tam Kurulum"
    else
      "Seçili Modüller"
    end
  end

  def info do
    %{
      ok: true,
      product: "NOTINGEN",
      node_name: name(),
      deployment_mode: deployment_mode(),
      mode_label: mode_label(),
      enabled_modules: enabled_modules(),
      all_modules: module_enabled?("all")
    }
  end

  def health do
    %{
      ok: true,
      node_name: name(),
      deployment_mode: deployment_mode()
    }
  end

  def home_path do
    cond do
      module_enabled?("notes") -> "/admin/notingen"
      module_enabled?("onay") -> "/admin/approvals"
      module_enabled?("activities") -> "/admin/notingen/isler"
      module_enabled?("messages") -> "/admin/messages"
      module_enabled?("passwords") -> "/admin/passwords"
      true -> "/admin/notingen/sunucu-ayrimi"
    end
  end

  def parse_mode(value), do: normalize_mode(value)

  def parse_modules(value) when is_list(value) do
    value
    |> Enum.map(&canonical_module/1)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  def parse_modules(value) when is_binary(value) do
    value
    |> String.split([",", " ", ";"], trim: true)
    |> parse_modules()
  end

  def parse_modules(_), do: ["all"]

  def canonical_module(value) when is_atom(value), do: canonical_module(Atom.to_string(value))

  def canonical_module(value) when is_binary(value) do
    key = value |> String.trim() |> String.downcase()
    mapped = Map.get(@aliases, key, key)

    cond do
      mapped == "" -> nil
      mapped == "all" -> "all"
      known_module?(mapped) -> mapped
      true -> nil
    end
  end

  def canonical_module(_), do: nil

  def module_for_path(path) when is_binary(path) do
    path = path |> String.split("?") |> hd() |> String.trim_trailing("/")
    path = if path == "", do: "/", else: path

    cond do
      always_local_path?(path) ->
        nil

      path == "/admin/approvals" or String.starts_with?(path, "/admin/approvals/") ->
        "onay"

      path == "/g" or String.starts_with?(path, "/g/") ->
        "onay"

      path == "/api/approvals" or String.starts_with?(path, "/api/approvals/") ->
        "onay"

      path == "/admin/messages" or String.starts_with?(path, "/admin/messages/") ->
        "messages"

      path == "/admin/passwords" or String.starts_with?(path, "/admin/passwords/") ->
        "passwords"

      path == "/admin/notingen/isler" or String.starts_with?(path, "/admin/notingen/isler/") ->
        "activities"

      notes_path?(path) ->
        "notes"

      true ->
        nil
    end
  end

  def module_for_path(_), do: nil

  def list_routes(user_id) when is_integer(user_id) do
    rows =
      Repo.all(from r in ModuleRoute, where: r.user_id == ^user_id)
      |> Map.new(&{&1.module_id, &1})

    Enum.map(@catalog, fn item ->
      row = Map.get(rows, item.id)

      Map.merge(item, %{
        placement: (row && row.placement) || "local",
        remote_base_url: (row && row.remote_base_url) || "",
        last_probe_ok: row && row.last_probe_ok,
        last_probe_at: row && row.last_probe_at,
        last_probe_node_name: row && row.last_probe_node_name,
        last_probe_detail: row && row.last_probe_detail,
        local_enabled?: item.id == "all" or module_enabled?(item.id) or module_enabled?("all")
      })
    end)
  end

  def get_route(user_id, module_id) when is_integer(user_id) and is_binary(module_id) do
    case canonical_module(module_id) do
      nil -> nil
      id -> Repo.get_by(ModuleRoute, user_id: user_id, module_id: id)
    end
  end

  def put_route(user_id, module_id, attrs) when is_integer(user_id) and is_map(attrs) do
    with id when is_binary(id) <- canonical_module(module_id),
         placement <- normalize_placement(attrs["placement"] || attrs[:placement] || "local"),
         {:ok, url} <-
           normalize_remote_url(placement, attrs["remote_base_url"] || attrs[:remote_base_url]) do
      row =
        case Repo.get_by(ModuleRoute, user_id: user_id, module_id: id) do
          nil -> %ModuleRoute{user_id: user_id}
          existing -> existing
        end

      row
      |> ModuleRoute.changeset(%{
        module_id: id,
        placement: placement,
        remote_base_url: url
      })
      |> Repo.insert_or_update()
    else
      nil -> {:error, :unknown_module}
      {:error, reason} -> {:error, reason}
    end
  end

  def put_route(_, _, _), do: {:error, :invalid}

  def remote_base_url(user_id, module_id) when is_integer(user_id) do
    id = canonical_module(module_id)

    specific = id && get_route(user_id, id)
    all = get_route(user_id, "all")

    cond do
      match?(
        %ModuleRoute{placement: "remote", remote_base_url: url} when is_binary(url) and url != "",
        specific
      ) ->
        specific.remote_base_url

      id != "all" and
          match?(
            %ModuleRoute{placement: "remote", remote_base_url: url}
            when is_binary(url) and url != "",
            all
          ) ->
        all.remote_base_url

      true ->
        nil
    end
  end

  def remote_base_url(_, _), do: nil

  def remote_target(user_id, path) when is_integer(user_id) and is_binary(path) do
    case module_for_path(path) do
      nil ->
        nil

      module_id ->
        case remote_base_url(user_id, module_id) do
          nil -> nil
          base -> join_url(base, path)
        end
    end
  end

  def remote_target(_, _), do: nil

  def record_probe(user_id, module_id, result) when is_integer(user_id) do
    id = canonical_module(module_id)

    if is_nil(id) do
      {:error, :unknown_module}
    else
      row =
        case Repo.get_by(ModuleRoute, user_id: user_id, module_id: id) do
          nil -> %ModuleRoute{user_id: user_id, module_id: id, placement: "remote"}
          existing -> existing
        end

      {ok?, node_name, detail} = probe_fields(result)

      row
      |> ModuleRoute.changeset(%{
        module_id: id,
        placement: row.placement || "remote",
        remote_base_url: row.remote_base_url,
        last_probe_ok: ok?,
        last_probe_at: DateTime.utc_now() |> DateTime.truncate(:second),
        last_probe_node_name: node_name,
        last_probe_detail: detail
      })
      |> Repo.insert_or_update()
    end
  end

  def compose_snippet(:full), do: compose_snippet("full")
  def compose_snippet(:onay), do: compose_snippet("onay")

  def compose_snippet("full") do
    """
    # Tüm NOTINGEN kendi sunucunda / bilgisayarında
    cp deploy/self-host/.env.example deploy/self-host/.env
    # .env içindeki CHANGE_ME değerlerini kendi ürettiğin sırlarla değiştir
    docker compose -f deploy/self-host/docker-compose.full.yml --env-file deploy/self-host/.env up -d --build
    # Sağlık: curl -s http://localhost:4000/api/node/info
    """
    |> String.trim()
  end

  def compose_snippet("onay") do
    """
    # Yalnız Şirket Onay ayrı düğümde
    cp deploy/self-host/.env.example deploy/self-host/.env
    # .env: NOTINGEN_DEPLOYMENT_MODE=isolated
    # .env: NOTINGEN_ENABLED_MODULES=onay
    docker compose -f deploy/self-host/docker-compose.module-only.yml --env-file deploy/self-host/.env up -d --build
    # Sağlık: curl -s http://localhost:4001/api/node/info
    """
    |> String.trim()
  end

  def compose_snippet(_), do: compose_snippet("full")

  def env_snippet("onay") do
    """
    NOTINGEN_NODE_NAME=sirket-onay
    NOTINGEN_DEPLOYMENT_MODE=isolated
    NOTINGEN_ENABLED_MODULES=onay
    PHX_HOST=localhost
    PHX_SCHEME=http
    PORT=4000
    """
    |> String.trim()
  end

  def env_snippet(_) do
    """
    NOTINGEN_NODE_NAME=sirket-notingen
    NOTINGEN_DEPLOYMENT_MODE=full
    NOTINGEN_ENABLED_MODULES=all
    PHX_HOST=localhost
    PHX_SCHEME=http
    PORT=4000
    """
    |> String.trim()
  end

  def normalize_base_url(url) when is_binary(url) do
    trimmed = url |> String.trim() |> String.trim_trailing("/")
    uri = URI.parse(trimmed)

    cond do
      trimmed == "" ->
        {:error, :blank_url}

      uri.scheme not in ["http", "https"] ->
        {:error, :invalid_url}

      not is_binary(uri.host) or uri.host == "" ->
        {:error, :invalid_url}

      is_binary(uri.userinfo) and uri.userinfo != "" ->
        {:error, :invalid_url}

      metadata_host?(uri.host) ->
        {:error, :blocked_url}

      true ->
        {:ok, trimmed}
    end
  end

  def normalize_base_url(_), do: {:error, :invalid_url}

  defp isolatable_ids do
    @catalog
    |> Enum.map(& &1.id)
    |> Enum.reject(&(&1 == "all"))
  end

  defp normalize_mode(value) when is_atom(value), do: normalize_mode(Atom.to_string(value))

  defp normalize_mode(value) when is_binary(value) do
    mode = value |> String.trim() |> String.downcase()
    if mode in @modes, do: mode, else: "full"
  end

  defp normalize_mode(_), do: "full"

  defp normalize_placement(value) when is_binary(value) do
    placement = value |> String.trim() |> String.downcase()
    if placement in @placements, do: placement, else: "local"
  end

  defp normalize_placement(_), do: "local"

  defp normalize_remote_url("local", _), do: {:ok, nil}

  defp normalize_remote_url("remote", url), do: normalize_base_url(url || "")

  defp join_url(base, path) do
    base = String.trim_trailing(base, "/")
    path = if String.starts_with?(path, "/"), do: path, else: "/" <> path
    base <> path
  end

  defp always_local_path?(path) do
    path in [
      "/",
      "/login",
      "/login/totp",
      "/register",
      "/logout",
      "/healthz",
      "/api/node/info",
      "/admin/notingen/moduller",
      "/admin/notingen/sunucu-ayrimi",
      "/admin/notingen/deneme",
      "/admin/profile",
      "/admin/api-tokens",
      "/admin/dashboard"
    ] or
      String.starts_with?(path, "/admin/notingen/deneme/") or
      String.starts_with?(path, "/session/") or
      String.starts_with?(path, "/auth/") or
      String.starts_with?(path, "/locale/")
  end

  defp notes_path?(path) do
    path == "/admin/notingen" or
      String.starts_with?(path, "/admin/notingen/") or
      path == "/admin/links/save" or
      String.starts_with?(path, "/p/") or
      String.starts_with?(path, "/admin/documents/") or
      path == "/admin/bookmarks/export"
  end

  defp metadata_host?(host) do
    down = String.downcase(host)

    down in ["metadata.google.internal", "metadata.internal", "metadata"] or
      down == "169.254.169.254"
  end

  defp probe_fields({:ok, info}) when is_map(info) do
    {true, info[:node_name] || info["node_name"], "ok"}
  end

  defp probe_fields({:error, reason}) do
    {false, nil, reason |> inspect() |> String.slice(0, 180)}
  end

  defp probe_fields(_), do: {false, nil, "probe_failed"}
end
