defmodule EAnyPanelWeb.BlogSettingsLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Blog

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     socket
     |> allow_upload(:avatar,
       accept: ~w(image/jpeg image/png image/webp),
       max_entries: 1,
       max_file_size: 10_000_000
     )
     |> load(user)}
  end

  @impl true
  def handle_event("activate", %{"blog" => params}, socket) do
    user = socket.assigns.current_user

    case Blog.activate(user, params["handle"], params) do
      {:ok, _site} ->
        {:noreply, socket |> put_flash(:info, "Blog açıldı.") |> load(user)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_text(reason))}
    end
  end

  def handle_event("validate_avatar", _params, socket), do: {:noreply, socket}

  def handle_event("save_avatar", _params, socket) do
    user = socket.assigns.current_user

    results =
      consume_uploaded_entries(socket, :avatar, fn %{path: path}, entry ->
        bytes = File.read!(path)
        {:ok, Blog.set_avatar(user, entry.client_name, bytes, entry.client_type)}
      end)

    case results do
      [{:ok, _}] ->
        {:noreply, socket |> put_flash(:info, "Profil fotoğrafı kaydedildi.") |> load(user)}

      _ ->
        {:noreply, put_flash(socket, :error, "Fotoğraf kaydedilemedi.")}
    end
  end

  def handle_event("save_profile", %{"blog" => params}, socket) do
    user = socket.assigns.current_user

    case Blog.update_profile(user, params) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Profil kaydedildi.") |> load(user)}
      {:error, reason} -> {:noreply, put_flash(socket, :error, error_text(reason))}
    end
  end

  def handle_event("save_handle", %{"blog" => params}, socket) do
    user = socket.assigns.current_user

    case Blog.change_handle(user, params["handle"]) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Adres güncellendi.") |> load(user)}
      {:error, reason} -> {:noreply, put_flash(socket, :error, error_text(reason))}
    end
  end

  def handle_event("save_domain", %{"blog" => params}, socket) do
    user = socket.assigns.current_user

    case Blog.set_custom_domain(user, params["custom_domain"]) do
      {:ok, _} ->
        {:noreply,
         socket |> put_flash(:info, "Alan adı kaydedildi. DNS kaydını ekleyin.") |> load(user)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_text(reason))}
    end
  end

  def handle_event("check_domain", _, socket) do
    user = socket.assigns.current_user
    {_result, info} = Blog.check_custom_domain(user)

    flash =
      if info.txt_ok do
        "Alan adı doğrulandı."
      else
        "TXT kaydı henüz görünmüyor."
      end

    {:noreply, socket |> put_flash(:info, flash) |> load(user)}
  end

  def handle_event("clear_domain", _, socket) do
    user = socket.assigns.current_user
    _ = Blog.clear_custom_domain(user)
    {:noreply, socket |> put_flash(:info, "Alan adı kaldırıldı.") |> load(user)}
  end

  def handle_event("delete_blog", _, socket) do
    user = socket.assigns.current_user
    _ = Blog.delete_blog(user)
    {:noreply, socket |> put_flash(:info, "Blog silindi. Notlar duruyor.") |> load(user)}
  end

  defp load(socket, user) do
    site = Blog.get_site_for_user(user.id)

    socket
    |> assign(
      current_scope: %{user: user},
      page_title: "Blog",
      site: site,
      dns: site && Blog.dns_instructions(site),
      export: Blog.export(user),
      form:
        to_form(
          %{
            "handle" => (site && site.handle) || "",
            "display_name" => (site && site.display_name) || "",
            "bio" => (site && site.bio) || "",
            "links" => (site && site.links) || "",
            "custom_domain" => (site && site.custom_domain) || ""
          },
          as: :blog
        )
    )
  end

  defp error_text(:reserved_handle), do: "Bu adres kullanılamaz."
  defp error_text(:taken), do: "Bu adres alınmış."
  defp error_text(:invalid_handle), do: "Adres en az iki karakter olmalı."
  defp error_text(:guest), do: "Blog için kayıtlı hesap gerekir."
  defp error_text(:platform_domain), do: "NOTINGEN alan adı kullanılamaz."
  defp error_text(:invalid_domain), do: "Geçerli bir alan adı girin."
  defp error_text(_), do: "Kaydedilemedi."

  @impl true
  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell flash={@flash} scope={@current_scope} current="blog" title="Blog">
      <section id="blog-settings" class="grid gap-4">
        <p class="text-sm opacity-70">
          Notunu yayınlayınca blog yazısı olur. Adresini seç, istersen kendi alan adını bağla.
        </p>

        <.form
          :if={is_nil(@site)}
          for={@form}
          id="blog-activate-form"
          phx-submit="activate"
          class="grid gap-3"
        >
          <.input field={@form[:handle]} label="Blog adresi" placeholder="ornek" />
          <.input field={@form[:display_name]} label="Görünen ad" />
          <button id="blog-activate" type="submit" class="btn btn-primary min-h-11">Blogu aç</button>
        </.form>

        <div :if={@site} id="blog-active" class="grid gap-4">
          <p id="blog-public-url" class="text-sm">
            <a class="link" href={Blog.canonical_home(@site)} target="_blank" rel="noopener">
              {Blog.canonical_home(@site)}
            </a>
          </p>
          <p :if={Blog.subdomains_ready?()} id="blog-subdomain-url" class="text-xs opacity-60">
            Aynı blog: {@site.handle}.{Blog.main_host()}
          </p>

          <form
            id="blog-avatar-form"
            phx-change="validate_avatar"
            phx-submit="save_avatar"
            class="grid gap-2"
          >
            <label class="text-sm" for={@uploads.avatar.ref}>Profil fotoğrafı</label>
            <.live_file_input upload={@uploads.avatar} />
            <button id="blog-save-avatar" type="submit" class="btn btn-outline min-h-11">
              Fotoğrafı kaydet
            </button>
          </form>

          <.form for={@form} id="blog-profile-form" phx-submit="save_profile" class="grid gap-3">
            <.input field={@form[:display_name]} label="Görünen ad" />
            <.input field={@form[:bio]} type="textarea" label="Kısa tanıtım" />
            <.input
              field={@form[:links]}
              type="textarea"
              label="Bağlantılar (https, her satıra bir)"
            />
            <button id="blog-save-profile" type="submit" class="btn btn-primary min-h-11">
              Kaydet
            </button>
          </.form>

          <.form for={@form} id="blog-handle-form" phx-submit="save_handle" class="grid gap-3">
            <.input field={@form[:handle]} label="Blog adresi" />
            <button id="blog-save-handle" type="submit" class="btn btn-outline min-h-11">
              Adresi değiştir
            </button>
          </.form>

          <section id="blog-domain" class="rounded-2xl border border-base-300 p-3 grid gap-2">
            <h2 class="font-semibold">Kendi alan adın</h2>
            <.form for={@form} id="blog-domain-form" phx-submit="save_domain" class="grid gap-2">
              <.input field={@form[:custom_domain]} label="Alan adı" placeholder="ornek.com" />
              <button id="blog-save-domain" type="submit" class="btn btn-outline min-h-11">
                Kaydet
              </button>
            </.form>
            <div :if={@dns && @dns.txt_name} id="blog-dns-help" class="text-sm grid gap-1">
              <p>TXT: {@dns.txt_name}</p>
              <p id="blog-dns-txt">{@dns.txt_value}</p>
              <p>CNAME: {@dns.cname_name} → {@dns.cname_value}</p>
              <p id="blog-domain-status">Durum: {@site.domain_status}</p>
              <button
                id="blog-check-domain"
                type="button"
                class="btn btn-outline min-h-11"
                phx-click="check_domain"
              >
                DNS kontrol et
              </button>
              <button
                id="blog-clear-domain"
                type="button"
                class="btn btn-ghost min-h-11"
                phx-click="clear_domain"
              >
                Alan adını kaldır
              </button>
            </div>
          </section>

          <section id="blog-export" class="text-sm">
            <p>{length(@export.posts)} yayın kaydı.</p>
            <a id="blog-export-link" class="link" href={~p"/admin/notingen/blog/export"}>
              Dışa aktar
            </a>
          </section>

          <button
            id="blog-delete"
            type="button"
            class="btn btn-ghost min-h-11"
            phx-click="delete_blog"
            data-confirm="Blog silinsin mi? Notlar kalır."
          >
            Blogu sil
          </button>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
