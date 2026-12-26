defmodule EAnyPanelWeb.DeployLive do
  @moduledoc """
  Mobile deploy approval gate. Notes home stays unchanged except a pending pill.
  """

  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Accounts
  alias EAnyPanel.DeployGate

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if Accounts.admin?(user) do
      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Canlıya alma",
         dry_run_sha: DeployGate.dry_run_sha()
       )
       |> load_requests()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu alan yalnızca yönetici içindir.")
       |> redirect(to: ~p"/admin/notingen")}
    end
  end

  def handle_event("approve", %{"id" => id}, socket) do
    case DeployGate.approve(id, socket.assigns.current_user) do
      {:ok, _request, _ticket} ->
        {:noreply,
         socket
         |> put_flash(:info, "Onaylandı. Deployer 15 dakika içinde bileti alır.")
         |> load_requests()}

      {:error, :not_pending} ->
        {:noreply, socket |> put_flash(:error, "Bu istek artık beklemiyor.") |> load_requests()}

      {:error, :gate_secret_missing} ->
        {:noreply, put_flash(socket, :error, "Deploy kapısı sırrı tanımlı değil.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Onaylanamadı.")}
    end
  end

  def handle_event("reject", %{"id" => id}, socket) do
    case DeployGate.reject(id, socket.assigns.current_user) do
      {:ok, _request} ->
        {:noreply,
         socket
         |> put_flash(:info, "İstek reddedildi.")
         |> load_requests()}

      {:error, _} ->
        {:noreply, socket |> put_flash(:error, "Reddedilemedi.") |> load_requests()}
    end
  end

  def handle_event("dry_run", params, socket) do
    attrs = %{
      "commit_sha" => params["commit_sha"],
      "branch" => params["branch"],
      "title" => params["title"]
    }

    case DeployGate.create_dry_run(attrs) do
      {:ok, _request} ->
        {:noreply,
         socket
         |> put_flash(:info, "Kuru deneme isteği oluştu. Onayla veya Reddet.")
         |> load_requests()}

      {:error, _} ->
        {:noreply,
         put_flash(socket, :error, "Kuru deneme oluşturulamadı. SHA 40 karakter olmalı.")}
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="deploy"
      title="Canlıya alma"
      show_fab={false}
    >
      <section id="deploy-home" class="grid min-w-0 gap-4">
        <p class="text-sm opacity-70">
          Bot yalnızca bekleyen istek açar. Canlıya alma sizin onayınızla başlar. Bilet tek kullanımlık ve 15 dakikadır.
        </p>

        <section id="deploy-pending" class="grid gap-3">
          <h2 class="text-sm font-semibold">Bekleyen istekler</h2>
          <p :if={@pending == []} id="deploy-pending-empty" class="text-sm opacity-60">
            Bekleyen canlıya alma yok.
          </p>
          <article
            :for={req <- @pending}
            id={"deploy-card-#{req.id}"}
            class="grid gap-3 rounded-2xl border border-base-300 bg-base-200/40 p-4"
          >
            <div class="flex items-start justify-between gap-2">
              <h3 class="text-base font-semibold leading-snug">{req.title}</h3>
              <span
                :if={req.has_migrations}
                id={"deploy-migrations-#{req.id}"}
                class="badge badge-warning shrink-0"
              >
                Göç var
              </span>
            </div>
            <p class="text-sm opacity-80">{req.summary}</p>
            <p class="text-xs opacity-70">
              <a
                id={"deploy-commit-#{req.id}"}
                href={DeployGate.github_commit_url(req.commit_sha)}
                target="_blank"
                rel="noopener noreferrer"
                class="underline"
              >
                {short_sha(req.commit_sha)}
              </a>
              · {req.branch} · {req.risk_level} · {req.requested_by}
            </p>
            <p class="text-xs opacity-50">{format_time(req.inserted_at)}</p>
            <div class="grid grid-cols-1 gap-2 sm:grid-cols-2">
              <button
                id={"deploy-approve-#{req.id}"}
                type="button"
                class="btn btn-primary min-h-14 text-base"
                phx-click="approve"
                phx-value-id={req.id}
              >
                Onayla ve Canlıya Al
              </button>
              <button
                id={"deploy-reject-#{req.id}"}
                type="button"
                class="btn btn-ghost min-h-14 text-base"
                phx-click="reject"
                phx-value-id={req.id}
              >
                Reddet
              </button>
            </div>
          </article>
        </section>

        <form
          id="deploy-dry-run-form"
          phx-submit="dry_run"
          class="grid gap-2 rounded-2xl border border-dashed border-base-300 p-4"
        >
          <p class="text-sm font-semibold">Kuru deneme</p>
          <p class="text-xs opacity-60">
            Telefon onayını dener. Canlı deployer bu kaydı almaz.
          </p>
          <input
            id="deploy-dry-run-title"
            name="title"
            class="input input-bordered min-h-11"
            value="Kuru deneme"
          />
          <input
            id="deploy-dry-run-sha"
            name="commit_sha"
            class="input input-bordered min-h-11 font-mono text-xs"
            value={@dry_run_sha}
          />
          <input
            id="deploy-dry-run-branch"
            name="branch"
            class="input input-bordered min-h-11"
            value="notingen-server-snapshot-20261211"
          />
          <button id="deploy-dry-run-submit" type="submit" class="btn btn-outline min-h-12">
            Kuru istek oluştur
          </button>
        </form>

        <section id="deploy-history" class="grid gap-2">
          <h2 class="text-sm font-semibold">Son işlemler</h2>
          <p :if={@history == []} id="deploy-history-empty" class="text-sm opacity-60">
            Henüz kayıt yok.
          </p>
          <article
            :for={req <- @history}
            id={"deploy-history-#{req.id}"}
            class="rounded-2xl border border-base-300 p-3"
          >
            <div class="flex items-center justify-between gap-2">
              <p class="truncate text-sm font-medium">{req.title}</p>
              <span id={"deploy-status-#{req.id}"} class="badge badge-ghost">
                {status_label(req.status)}
              </span>
            </div>
            <p class="mt-1 text-xs opacity-60">
              {short_sha(req.commit_sha)} · {req.requested_by}
            </p>
            <p :if={req.backup_path} class="mt-1 truncate text-xs opacity-60">
              Yedek: {req.backup_path}
            </p>
            <p :if={req.rollback_image} class="truncate text-xs opacity-60">
              Geri dönüş: {req.rollback_image}
            </p>
            <pre
              :if={req.result_log}
              id={"deploy-log-#{req.id}"}
              class="mt-2 max-h-32 overflow-auto whitespace-pre-wrap text-xs opacity-70"
            >{req.result_log}</pre>
          </article>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp load_requests(socket) do
    pending = DeployGate.list_pending()
    history = DeployGate.list_recent()
    assign(socket, pending: pending, history: history)
  end

  defp short_sha(sha) when is_binary(sha), do: String.slice(sha, 0, 7)
  defp short_sha(_), do: ""

  defp format_time(nil), do: ""

  defp format_time(%DateTime{} = datetime) do
    Calendar.strftime(datetime, "%Y-%m-%d %H:%M UTC")
  end

  defp status_label("pending"), do: "Bekliyor"
  defp status_label("approved"), do: "Onaylandı"
  defp status_label("rejected"), do: "Reddedildi"
  defp status_label("running"), do: "Çalışıyor"
  defp status_label("succeeded"), do: "Tamam"
  defp status_label("failed"), do: "Hata"
  defp status_label("rolled_back"), do: "Geri alındı"
  defp status_label("expired"), do: "Süresi doldu"
  defp status_label(other), do: other
end
