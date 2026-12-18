defmodule EAnyPanel.Infra do
  @moduledoc """
  Owner-scoped server inventory: pick a host → resources → running services → how to connect.

  Secrets stay in `personal_passwords` / Vaultwarden. This module stores metadata and URLs.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.Infra.{Host, Metrics, Service}

  def list_hosts(user_id) do
    Repo.all(
      from h in Host,
        where: h.user_id == ^user_id,
        order_by: [asc: h.sort_order, asc: h.name],
        preload: [:personal_password, services: ^services_query()]
    )
  end

  def get_host!(user_id, id) do
    Repo.one!(
      from h in Host,
        where: h.user_id == ^user_id and h.id == ^parse_id(id),
        preload: [:personal_password, services: ^services_query()]
    )
  end

  def get_host(user_id, id) do
    Repo.one(
      from h in Host,
        where: h.user_id == ^user_id and h.id == ^parse_id(id),
        preload: [:personal_password, services: ^services_query()]
    )
  end

  def create_host(user_id, attrs) do
    %Host{user_id: user_id}
    |> Host.changeset(attrs)
    |> Repo.insert()
  end

  def update_host(user_id, id, attrs) do
    case get_host(user_id, id) do
      nil ->
        {:error, :not_found}

      host ->
        host
        |> Host.changeset(attrs)
        |> Repo.update()
    end
  end

  def delete_host(user_id, id) do
    case get_host(user_id, id) do
      nil -> {:error, :not_found}
      host -> Repo.delete(host)
    end
  end

  def create_service(user_id, host_id, attrs) do
    with %Host{} = host <- get_host(user_id, host_id) do
      %Service{user_id: user_id, host_id: host.id}
      |> Service.changeset(attrs)
      |> Repo.insert()
    else
      nil -> {:error, :not_found}
    end
  end

  def update_service(user_id, id, attrs) do
    case get_service(user_id, id) do
      nil ->
        {:error, :not_found}

      service ->
        service
        |> Service.changeset(attrs)
        |> Repo.update()
    end
  end

  def delete_service(user_id, id) do
    case get_service(user_id, id) do
      nil -> {:error, :not_found}
      service -> Repo.delete(service)
    end
  end

  def get_service(user_id, id) do
    Repo.get_by(Service, id: parse_id(id), user_id: user_id)
  end

  def services_by_group(%Host{services: services}) when is_list(services) do
    services
    |> Enum.group_by(fn s -> s.group_name || default_group(s) end)
    |> Enum.sort_by(fn {group, _} -> group_rank(group) end)
  end

  def services_by_group(_), do: []

  def fetch_metrics(%Host{} = host), do: Metrics.fetch(host.metrics_url)

  def ssh_command(%Host{} = host), do: Host.ssh_command(host)

  @doc """
  Seeds a Kimsufi inventory when the owner has no hosts yet.
  Public URLs and stack paths only — no SSH passwords.
  """
  def ensure_defaults!(user_id) when is_integer(user_id) do
    case list_hosts(user_id) do
      [] ->
        seed_kimsufi_template!(user_id)

      hosts ->
        Enum.each(hosts, &ensure_known_services!(user_id, &1))
        list_hosts(user_id)
    end
  end

  defp ensure_known_services!(user_id, %Host{} = host) do
    existing = MapSet.new(host.services, & &1.name)

    kimsufi_services()
    |> Enum.filter(fn {_i, attrs} -> attrs["name"] not in existing end)
    |> Enum.each(fn {i, attrs} ->
      _ = create_service(user_id, host.id, Map.put(attrs, "sort_order", i))
    end)
  end

  defp seed_kimsufi_template!(user_id) do
    {:ok, host} =
      create_host(user_id, %{
        "name" => "Kimsufi",
        "provider" => "kimsufi",
        "hostname" => "ns3012031",
        "ssh_user" => "ubuntu",
        "ssh_port" => 2091,
        "metrics_url" => "https://netdata.e-any.online",
        "status_url" => "https://status.e-any.online",
        "portainer_url" => "https://portainer.e-any.online",
        "logs_url" => "https://logs.e-any.online",
        "notes" =>
          "Birincil sunucu. SSH host’u buraya yaz (IP). Anahtar/şifre Şifreler veya Vaultwarden’da.",
        "sort_order" => 0
      })

    Enum.each(kimsufi_services(), fn {i, attrs} ->
      {:ok, _} = create_service(user_id, host.id, Map.put(attrs, "sort_order", i))
    end)

    list_hosts(user_id)
  end

  defp kimsufi_services do
    [
      {0,
       svc(
         "Netdata",
         "monitor",
         "monitor",
         "İzleme",
         "https://netdata.e-any.online",
         "admin-netdata",
         "/mnt/data/stacks/admin",
         "Canlı CPU/RAM · tarayıcıda aç"
       )},
      {1,
       svc(
         "Uptime Kuma",
         "monitor",
         "monitor",
         "İzleme",
         "https://status.e-any.online",
         "admin-uptime",
         "/mnt/data/stacks/admin",
         "Servis sağlık panosu"
       )},
      {2,
       svc(
         "Portainer",
         "monitor",
         "monitor",
         "İzleme",
         "https://portainer.e-any.online",
         "admin-portainer",
         "/mnt/data/stacks/admin",
         "Docker UI · stack/konteyner"
       )},
      {3,
       svc(
         "Dozzle",
         "monitor",
         "monitor",
         "İzleme",
         "https://logs.e-any.online",
         "admin-dozzle",
         "/mnt/data/stacks/admin",
         "Canlı konteyner logları"
       )},
      {4,
       svc(
         "Tuxee",
         "shell",
         "desktop",
         "İzleme",
         "https://tuxee.e-any.online",
         nil,
         "/etc/tuxee",
         "Web masaüstü · dosya + kalıcı terminal · Aç"
       )},
      {5,
       svc(
         "e-any-panel",
         "docker",
         "panel",
         "NOTINGEN",
         "https://panel.e-any.online",
         "e-any-panel",
         "/mnt/data/stacks/e-any-panel",
         "Panel + NOTINGEN"
       )},
      {6,
       svc(
         "notingen-site",
         "docker",
         "site",
         "NOTINGEN",
         "https://notingen.com",
         "notingen-site",
         "/mnt/data/stacks/notingen-site",
         "Landing"
       )},
      {7,
       svc(
         "vaultwarden",
         "docker",
         "vault",
         "NOTINGEN",
         "https://vault.e-any.online",
         "vaultwarden",
         "/mnt/data/stacks/vaultwarden",
         "Kasa (Bitwarden uyumlu)"
       )},
      {8,
       svc(
         "core-nginx",
         "proxy",
         "nginx",
         "Çekirdek",
         "https://panel.e-any.online",
         "core-nginx",
         "/mnt/data/stacks/core",
         "NPM · 80/443/81"
       )},
      {9,
       svc(
         "core-postgres",
         "db",
         "postgres",
         "Çekirdek",
         nil,
         "core-postgres",
         "/mnt/data/stacks/core",
         "Panel DB · SSH tüneli veya iç ağ"
       )},
      {10,
       svc(
         "core-redis",
         "docker",
         "other",
         "Çekirdek",
         nil,
         "core-redis",
         "/mnt/data/stacks/core",
         "Redis · iç ağ"
       )},
      {11,
       svc(
         "agentandbot-core",
         "docker",
         "other",
         "Agent / AI",
         "https://qm.agentandbot.com",
         "qm-agentandbot-core",
         "/mnt/data/stacks/qm",
         "QM core"
       )},
      {12,
       svc(
         "omniroute",
         "docker",
         "other",
         "Agent / AI",
         "https://omni.e-any.online",
         "omniroute",
         "/mnt/data/stacks/omnirouter",
         "Omni router"
       )},
      {13,
       svc(
         "agent-zero",
         "docker",
         "other",
         "Agent / AI",
         nil,
         "agent-zero",
         "/mnt/data/stacks/agent-zero",
         "Yüksek RAM · :5175"
       )},
      {14,
       svc(
         "hummingbot-api",
         "docker",
         "other",
         "Trading",
         nil,
         "hummingbot-api",
         "/mnt/data/stacks/trading",
         "127.0.0.1:8000"
       )}
    ]
  end

  defp svc(name, kind, role, group, url, container, stack, hint) do
    %{
      "name" => name,
      "kind" => kind,
      "role" => role,
      "group_name" => group,
      "url" => url,
      "container_name" => container,
      "stack_path" => stack,
      "connect_hint" => hint
    }
  end

  defp default_group(%{kind: "monitor"}), do: "İzleme"
  defp default_group(%{role: "panel"}), do: "NOTINGEN"
  defp default_group(%{role: "site"}), do: "NOTINGEN"
  defp default_group(%{role: "vault"}), do: "NOTINGEN"
  defp default_group(%{role: "postgres"}), do: "Çekirdek"
  defp default_group(%{role: "nginx"}), do: "Çekirdek"
  defp default_group(_), do: "Diğer"

  defp group_rank("İzleme"), do: 0
  defp group_rank("NOTINGEN"), do: 1
  defp group_rank("Çekirdek"), do: 2
  defp group_rank("Agent / AI"), do: 3
  defp group_rank("Trading"), do: 4
  defp group_rank(_), do: 9

  defp services_query do
    from s in Service, order_by: [asc: s.sort_order, asc: s.name], preload: [:personal_password]
  end

  defp parse_id(id) when is_integer(id), do: id

  defp parse_id(id) do
    case Integer.parse(to_string(id)) do
      {int, ""} -> int
      _ -> -1
    end
  end
end
