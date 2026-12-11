defmodule EAnyPanelWeb.MatchLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Matchmaking

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    profile = Matchmaking.get_or_create_profile(user.id)

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Eşleşme",
       profile: profile,
       form: to_form(profile_params(profile), as: :profile),
       suggestions: Matchmaking.suggestions(user.id),
       incoming: Matchmaking.incoming(user.id)
     )}
  end

  def handle_event("save_profile", %{"profile" => attrs}, socket) do
    attrs =
      Map.put(attrs, "discoverable", attrs["discoverable"] in [true, "true", "on"])

    case Matchmaking.update_profile(socket.assigns.current_user.id, attrs) do
      {:ok, profile} ->
        {:noreply,
         socket
         |> assign(
           profile: profile,
           form: to_form(profile_params(profile), as: :profile),
           suggestions: Matchmaking.suggestions(socket.assigns.current_user.id)
         )
         |> put_flash(:info, "Profil kaydedildi")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kaydedilemedi")}
    end
  end

  def handle_event("interest", %{"id" => id} = params, socket) do
    reason = Map.get(params, "reason", "")

    {:ok, _} =
      Matchmaking.express_interest(socket.assigns.current_user.id, String.to_integer(id), reason)

    {:noreply,
     socket
     |> assign(suggestions: Matchmaking.suggestions(socket.assigns.current_user.id))
     |> put_flash(:info, "İstek gönderildi")}
  end

  def handle_event("accept", %{"id" => id}, socket) do
    {:ok, _intent, conv} =
      Matchmaking.accept(socket.assigns.current_user.id, String.to_integer(id))

    {:noreply, push_navigate(socket, to: ~p"/admin/messages/#{conv.id}")}
  end

  def handle_event("decline", %{"id" => id}, socket) do
    {:ok, _} = Matchmaking.decline(socket.assigns.current_user.id, String.to_integer(id))

    {:noreply, assign(socket, incoming: Matchmaking.incoming(socket.assigns.current_user.id))}
  end

  defp profile_params(p) do
    %{
      "headline" => p.headline || "",
      "offers" => p.offers || "",
      "seeks" => p.seeks || "",
      "city" => p.city || "",
      "tags" => p.tags || "",
      "discoverable" => p.discoverable
    }
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="match"
      title="Eşleşme"
      show_fab={false}
    >
      <section id="match-home" class="grid gap-5">
        <p class="text-sm opacity-70">
          Yalnızca bu profil alanları kullanılır. Notlar ve şifreler eşleşmeye girmez. Keşfedilebilirlik kapalıysa öneri almazsınız.
        </p>

        <.form
          for={@form}
          id="match-profile-form"
          phx-submit="save_profile"
          class="grid gap-3 rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <.input field={@form[:headline]} label="Başlık" />
          <.input field={@form[:offers]} type="textarea" label="Sunduklarım" rows="3" />
          <.input field={@form[:seeks]} type="textarea" label="Aradıklarım" rows="3" />
          <.input field={@form[:city]} label="Şehir" />
          <.input field={@form[:tags]} label="Etiketler" placeholder="ürün, sap, freelance" />
          <.input field={@form[:discoverable]} type="checkbox" label="Keşfedilebilir ol" />
          <button type="submit" class="btn btn-primary min-h-11 w-fit">Kaydet</button>
        </.form>

        <section id="match-incoming" class="grid gap-2">
          <h2 class="font-semibold">Gelen istekler</h2>
          <p :if={@incoming == []} class="text-sm opacity-60">İstek yok.</p>
          <article
            :for={i <- @incoming}
            id={"intent-#{i.id}"}
            class="rounded-xl border border-base-300 bg-base-100 p-3"
          >
            <p class="text-sm font-medium">{i.from_user && i.from_user.email}</p>
            <p class="text-xs opacity-70">{i.reason}</p>
            <div class="mt-2 flex gap-2">
              <button
                class="btn btn-primary btn-sm min-h-11"
                type="button"
                phx-click="accept"
                phx-value-id={i.from_user_id}
              >
                Kabul · sohbet aç
              </button>
              <button
                class="btn btn-ghost btn-sm min-h-11"
                type="button"
                phx-click="decline"
                phx-value-id={i.from_user_id}
              >
                Reddet
              </button>
            </div>
          </article>
        </section>

        <section id="match-suggestions" class="grid gap-2">
          <h2 class="font-semibold">Öneriler</h2>
          <p
            :if={!@profile.discoverable}
            id="match-closed"
            class="rounded-xl border border-base-300 bg-base-100 p-3 text-sm opacity-80"
          >
            Keşfedilebilirlik kapalı — size öneri gösterilmez ve başkalarına görünmezsiniz.
          </p>
          <p
            :if={@profile.discoverable and @suggestions == []}
            id="match-empty"
            class="text-sm opacity-60"
          >
            Öneri yok. Başlık / sunduklarım / aradıklarımı doldurun.
          </p>
          <article
            :for={s <- @suggestions}
            id={"suggest-#{s.user_id}"}
            class="rounded-xl border border-base-300 bg-base-100 p-3"
          >
            <p class="font-medium">{s.headline}</p>
            <p class="text-xs opacity-70">{s.user && s.user.email} · {s.city}</p>
            <p class="mt-1 text-sm">{s.match_reason}</p>
            <button
              type="button"
              class="btn btn-outline btn-sm mt-2 min-h-11"
              phx-click="interest"
              phx-value-id={s.user_id}
              phx-value-reason={s.match_reason}
            >
              İlgi göster
            </button>
          </article>
        </section>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end
end
