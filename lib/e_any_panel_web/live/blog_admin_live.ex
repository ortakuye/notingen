defmodule EAnyPanelWeb.BlogAdminLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Blog

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if EAnyPanel.Accounts.admin?(user) do
      {:ok, load(socket, user)}
    else
      {:ok, socket |> put_flash(:error, "Yetki yok.") |> redirect(to: ~p"/admin/notingen")}
    end
  end

  @impl true
  def handle_event("takedown", %{"id" => id}, socket) do
    _ = Blog.take_down_post(socket.assigns.current_user, String.to_integer(id))
    {:noreply, load(socket, socket.assigns.current_user)}
  end

  def handle_event("suspend", %{"id" => id}, socket) do
    _ = Blog.suspend_site(socket.assigns.current_user, String.to_integer(id))
    {:noreply, load(socket, socket.assigns.current_user)}
  end

  def handle_event("close", %{"id" => id}, socket) do
    _ = Blog.close_report(socket.assigns.current_user, String.to_integer(id))
    {:noreply, load(socket, socket.assigns.current_user)}
  end

  defp load(socket, user) do
    assign(socket,
      current_scope: %{user: user},
      page_title: "Blog bildirimleri",
      reports: Blog.list_open_reports()
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="blog-admin"
      title="Blog bildirimleri"
    >
      <section id="blog-admin" class="grid gap-3">
        <p :if={@reports == []} id="blog-admin-empty">Açık bildirim yok.</p>
        <article
          :for={report <- @reports}
          id={"blog-report-#{report.id}"}
          class="rounded-2xl border border-base-300 p-3"
        >
          <p>{report.reason} · {report.site && report.site.handle}</p>
          <p class="text-sm opacity-70">{report.detail}</p>
          <div class="mt-2 flex flex-wrap gap-2">
            <button
              :if={report.blog_post_id}
              id={"blog-takedown-#{report.id}"}
              type="button"
              class="btn btn-outline min-h-11"
              phx-click="takedown"
              phx-value-id={report.blog_post_id}
            >
              Yazıyı kaldır
            </button>
            <button
              :if={report.site}
              id={"blog-suspend-#{report.id}"}
              type="button"
              class="btn btn-outline min-h-11"
              phx-click="suspend"
              phx-value-id={report.site.id}
            >
              Blogu askıya al
            </button>
            <button
              id={"blog-close-#{report.id}"}
              type="button"
              class="btn btn-ghost min-h-11"
              phx-click="close"
              phx-value-id={report.id}
            >
              Kapat
            </button>
          </div>
        </article>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
