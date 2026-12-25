defmodule EAnyPanelWeb.AkisLive do
  @moduledoc "Note-themed Akış: personal RSS/pins and opt-in Ortak Akış."
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{Akis, Messaging}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if Akis.enabled?(user.id) do
      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: "Akış",
         tab: "benim",
         feeds: [],
         cards_empty?: true,
         cards: [],
         category: "",
         hashtag: "",
         sort: "yeni",
         notes: [],
         peers: [],
         peer_query: "",
         open_note_id: nil,
         open_note_kind: nil,
         open_note_record_id: nil,
         open_send_id: nil,
         open_send_kind: nil,
         open_send_record_id: nil,
         share_url: nil,
         pin_form: to_form(%{"url" => ""}, as: :pin),
         rss_form: to_form(%{"url" => ""}, as: :rss),
         idea_form:
           to_form(%{"title" => "", "body" => "", "category" => "Fikir", "tags" => ""}, as: :idea),
         note_form: to_form(%{"body" => ""}, as: :margin),
         send_form: to_form(%{"peer_id" => "", "note" => ""}, as: :send)
       )
       |> stream(:cards, [])}
    else
      {:ok,
       socket
       |> put_flash(:info, "Akış için önce Ben → Modüller’den Akış’ı açın.")
       |> push_navigate(to: ~p"/admin/notingen/moduller")}
    end
  end

  def handle_params(params, _uri, socket) do
    if Akis.enabled?(socket.assigns.current_user.id) do
      tab = if params["tab"] == "ortak", do: "ortak", else: "benim"

      {:noreply,
       socket
       |> assign(
         tab: tab,
         category: Map.get(params, "kategori", socket.assigns.category || ""),
         hashtag: Map.get(params, "etiket", socket.assigns.hashtag || ""),
         sort: Map.get(params, "sira", socket.assigns.sort || "yeni")
       )
       |> load_tab()}
    else
      {:noreply, socket}
    end
  end

  def handle_event("pin", %{"pin" => %{"url" => url}}, socket) do
    case Akis.pin_url(socket.assigns.current_user.id, url) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(pin_form: to_form(%{"url" => ""}, as: :pin))
         |> put_flash(:info, "Bağlantı pinlendi")
         |> push_event("akis-clear", %{id: "akis-pin-url"})
         |> load_tab()}

      {:error, :blocked_url} ->
        {:noreply, put_flash(socket, :error, "Bu adres alınamaz")}

      _ ->
        {:noreply, put_flash(socket, :error, "Geçerli bir http(s) bağlantısı yapıştırın")}
    end
  end

  def handle_event("add_feed", %{"rss" => %{"url" => url}}, socket) do
    case Akis.add_feed(socket.assigns.current_user.id, url) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(rss_form: to_form(%{"url" => ""}, as: :rss))
         |> put_flash(:info, "Kaynak eklendi")
         |> push_event("akis-clear", %{id: "akis-rss-url"})
         |> load_tab()}

      {:error, :invalid_url} ->
        {:noreply, put_flash(socket, :error, "Geçerli bir RSS/Atom adresi girin")}

      _ ->
        {:noreply, put_flash(socket, :error, "Kaynak eklenemedi")}
    end
  end

  def handle_event("remove_feed", %{"id" => id}, socket) do
    _ = Akis.remove_feed(socket.assigns.current_user.id, id)
    {:noreply, load_tab(socket)}
  end

  def handle_event("refresh", _, socket) do
    _ = Akis.refresh_feeds(socket.assigns.current_user.id, force: true)
    {:noreply, socket |> put_flash(:info, "Akış yenilendi") |> load_tab()}
  end

  def handle_event("publish_idea", %{"idea" => params}, socket) do
    case Akis.publish_idea(socket.assigns.current_user.id, params) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           idea_form:
             to_form(%{"title" => "", "body" => "", "category" => "Fikir", "tags" => ""},
               as: :idea
             )
         )
         |> put_flash(:info, "Fikir Ortak Akış’ta")
         |> push_event("akis-clear", %{id: "akis-idea-title"})
         |> push_event("akis-clear", %{id: "akis-idea-body"})
         |> load_tab()}

      {:error, :not_shareable} ->
        {:noreply, put_flash(socket, :error, "Şifre içeren not yayınlanamaz")}

      _ ->
        {:noreply, put_flash(socket, :error, "Yayınlanamadı")}
    end
  end

  def handle_event("publish_note", %{"note_id" => id, "category" => category}, socket) do
    case Akis.publish_note(socket.assigns.current_user.id, id, %{"category" => category}) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Not Ortak Akış’ta") |> load_tab()}

      {:error, :not_shareable} ->
        {:noreply, put_flash(socket, :error, "Şifre içeren not yayınlanamaz")}

      _ ->
        {:noreply, put_flash(socket, :error, "Not yayınlanamadı")}
    end
  end

  def handle_event("toggle_publish", %{"kind" => "item", "id" => id}, socket) do
    user_id = socket.assigns.current_user.id
    cards = Akis.list_personal(user_id)
    card = Enum.find(cards, &(&1.record_id == String.to_integer(id)))

    result =
      if card && card.published? do
        Akis.unpublish_item(user_id, id)
      else
        Akis.publish_item(user_id, id, %{})
      end

    case result do
      {:ok, _} -> {:noreply, load_tab(socket)}
      _ -> {:noreply, put_flash(socket, :error, "Yayın durumu değişmedi")}
    end
  end

  def handle_event("unpublish_post", %{"id" => id}, socket) do
    _ = Akis.unpublish_post(socket.assigns.current_user.id, id)
    {:noreply, load_tab(socket)}
  end

  def handle_event("vote", %{"kind" => kind, "id" => id}, socket) do
    _ = Akis.toggle_vote(socket.assigns.current_user.id, kind, id)
    {:noreply, load_tab(socket)}
  end

  def handle_event("open_note", %{"id" => id, "kind" => kind, "card_id" => card_id}, socket) do
    {:noreply,
     socket
     |> assign(
       open_note_id: id,
       open_note_kind: kind,
       open_note_record_id: card_id,
       open_send_id: nil
     )
     |> reinsert_cards()
     |> push_event("akis-scroll", %{id: "akis-note-sheet"})}
  end

  def handle_event(
        "save_note",
        %{"margin" => %{"body" => body}, "kind" => kind, "card_id" => id},
        socket
      ) do
    case Akis.add_annotation(socket.assigns.current_user.id, kind, id, body) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           open_note_id: nil,
           open_note_kind: nil,
           open_note_record_id: nil,
           note_form: to_form(%{"body" => ""}, as: :margin)
         )
         |> put_flash(:info, "Not eklendi")
         |> load_tab()}

      _ ->
        {:noreply, put_flash(socket, :error, "Not yazın")}
    end
  end

  def handle_event("pin_self", %{"kind" => kind, "id" => id}, socket) do
    case Akis.pin_to_notes(socket.assigns.current_user.id, kind, id) do
      {:ok, note} ->
        {:noreply,
         socket
         |> put_flash(:info, "Notlarınıza kaydedildi")
         |> push_navigate(to: ~p"/admin/notingen/n/#{note.id}")}

      _ ->
        {:noreply, put_flash(socket, :error, "Nota kaydedilemedi")}
    end
  end

  def handle_event("open_send", %{"id" => id, "kind" => kind}, socket) do
    {:noreply,
     socket
     |> assign(
       open_send_id: kind <> "-" <> id,
       open_send_kind: kind,
       open_send_record_id: id,
       open_note_id: nil,
       share_url: nil
     )
     |> reinsert_cards()
     |> push_event("akis-scroll", %{id: "akis-send-sheet"})}
  end

  def handle_event("search_peer", %{"q" => q}, socket) do
    peers =
      if String.trim(q) == "" do
        []
      else
        Messaging.searchable_peers(socket.assigns.current_user.id, q)
      end

    {:noreply, socket |> assign(peer_query: q, peers: peers) |> reinsert_cards()}
  end

  def handle_event("send_friend", %{"send" => params, "kind" => kind, "card_id" => id}, socket) do
    case Akis.send_to_friend(
           socket.assigns.current_user.id,
           params["peer_id"],
           kind,
           id,
           params["note"]
         ) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(
           open_send_id: nil,
           open_send_kind: nil,
           open_send_record_id: nil,
           peers: [],
           peer_query: ""
         )
         |> put_flash(:info, "Arkadaşına gönderildi")}

      _ ->
        {:noreply, put_flash(socket, :error, "Gönderilemedi. Bir kişi seçin.")}
    end
  end

  def handle_event("copy_link", %{"url" => url}, socket) do
    {:noreply, socket |> assign(share_url: url) |> reinsert_cards()}
  end

  def handle_event("filter", params, socket) do
    {:noreply,
     push_patch(socket,
       to:
         ~p"/admin/notingen/akis?#{%{tab: "ortak", kategori: params["kategori"] || "", etiket: params["etiket"] || "", sira: params["sira"] || socket.assigns.sort}}"
     )}
  end

  defp load_tab(socket) do
    user_id = socket.assigns.current_user.id

    cards =
      if socket.assigns.tab == "ortak" do
        Akis.list_shared(user_id,
          category: socket.assigns.category,
          hashtag: socket.assigns.hashtag,
          sort: socket.assigns.sort
        )
      else
        _ = Akis.refresh_feeds(user_id)
        Akis.list_personal(user_id)
      end

    socket
    |> assign(
      feeds: Akis.list_feeds(user_id),
      cards: cards,
      cards_empty?: cards == [],
      notes: Akis.recent_notes(user_id)
    )
    |> stream(:cards, cards, reset: true)
  end

  defp reinsert_cards(socket) do
    Enum.reduce(socket.assigns.cards, socket, fn card, sock ->
      stream_insert(sock, :cards, card)
    end)
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="akis"
      title="Akış"
      show_fab={false}
    >
      <section id="akis-home" class="grid min-w-0 max-w-full gap-4 overflow-x-hidden">
        <div>
          <p class="text-sm font-semibold text-primary">Akış</p>
          <h1 class="text-2xl font-bold">Not kartları, gürültüsüz</h1>
          <p class="mt-1 text-sm opacity-70">
            Kişisel akışınız size aittir. Ortak Akış yalnızca sizin yayınladığınız kartları gösterir.
          </p>
        </div>

        <div id="akis-tabs" class="flex gap-2">
          <.link
            id="akis-tab-benim"
            patch={~p"/admin/notingen/akis"}
            class={[
              "btn btn-sm min-h-11",
              if(@tab == "benim", do: "btn-primary", else: "btn-outline")
            ]}
          >
            Benim Akışım
          </.link>
          <.link
            id="akis-tab-ortak"
            patch={~p"/admin/notingen/akis?tab=ortak"}
            class={[
              "btn btn-sm min-h-11",
              if(@tab == "ortak", do: "btn-primary", else: "btn-outline")
            ]}
          >
            Ortak Akış
          </.link>
        </div>

        <div :if={@tab == "benim"} id="akis-personal" class="grid gap-3">
          <.form for={@pin_form} id="akis-pin-form" phx-submit="pin" class="grid gap-2">
            <.input
              field={@pin_form[:url]}
              id="akis-pin-url"
              type="url"
              label="Link Pinle"
              placeholder="YouTube, TikTok, haber veya herhangi bir adres"
              class="input input-bordered min-h-11 w-full"
            />
            <button id="akis-pin-submit" type="submit" class="btn btn-primary min-h-11">
              Pinle
            </button>
          </.form>

          <.form for={@rss_form} id="akis-rss-form" phx-submit="add_feed" class="grid gap-2">
            <.input
              field={@rss_form[:url]}
              id="akis-rss-url"
              type="url"
              label="RSS / Atom kaynağı"
              placeholder="https://ornek.com/feed.xml"
              class="input input-bordered min-h-11 w-full"
            />
            <div class="flex flex-wrap gap-2">
              <button id="akis-rss-submit" type="submit" class="btn btn-outline min-h-11">
                Kaynak ekle
              </button>
              <button
                id="akis-refresh"
                type="button"
                class="btn btn-ghost min-h-11"
                phx-click="refresh"
              >
                Yenile
              </button>
            </div>
          </.form>

          <ul id="akis-feed-list" class="grid gap-2">
            <li
              :for={feed <- @feeds}
              id={"akis-feed-#{feed.id}"}
              class="flex min-w-0 items-center justify-between gap-2 rounded-xl border border-base-300 px-3 py-2"
            >
              <div class="min-w-0">
                <p class="truncate text-sm font-medium">{feed.title}</p>
                <p class="truncate text-xs opacity-60">{feed.url}</p>
                <p
                  :if={feed.last_error != ""}
                  id={"akis-feed-error-#{feed.id}"}
                  class="text-xs text-error"
                >
                  {feed.last_error}
                </p>
              </div>
              <button
                id={"akis-feed-remove-#{feed.id}"}
                type="button"
                class="btn btn-ghost btn-sm min-h-11"
                phx-click="remove_feed"
                phx-value-id={feed.id}
              >
                Kaldır
              </button>
            </li>
          </ul>
        </div>

        <div :if={@tab == "ortak"} id="akis-shared" class="grid gap-3">
          <.form for={@idea_form} id="akis-idea-form" phx-submit="publish_idea" class="grid gap-2">
            <.input
              field={@idea_form[:title]}
              id="akis-idea-title"
              label="Fikir başlığı"
              class="input input-bordered min-h-11 w-full"
            />
            <.input
              field={@idea_form[:body]}
              id="akis-idea-body"
              type="textarea"
              label="Kısa not"
              class="textarea textarea-bordered min-h-24 w-full"
            />
            <.input
              field={@idea_form[:category]}
              id="akis-idea-category"
              type="select"
              label="Kategori"
              class="select select-bordered min-h-11 w-full"
              options={Enum.map(Akis.categories(), &{&1, &1})}
            />
            <.input
              field={@idea_form[:tags]}
              id="akis-idea-tags"
              label="Etiket"
              placeholder="#Fikri"
              class="input input-bordered min-h-11 w-full"
            />
            <button id="akis-idea-submit" type="submit" class="btn btn-primary min-h-11">
              Ortak Akışta Yayınla
            </button>
          </.form>

          <form id="akis-publish-note-form" phx-submit="publish_note" class="grid gap-2">
            <label class="text-sm" for="akis-publish-note-id">Kendi notunu yayınla</label>
            <select
              id="akis-publish-note-id"
              name="note_id"
              class="select select-bordered min-h-11 w-full"
            >
              <option :for={note <- @notes} value={note.id}>{note.title}</option>
            </select>
            <select
              id="akis-publish-note-category"
              name="category"
              class="select select-bordered min-h-11 w-full"
            >
              <option :for={cat <- Akis.categories()} value={cat}>{cat}</option>
            </select>
            <button id="akis-publish-note-submit" type="submit" class="btn btn-outline min-h-11">
              Notu yayınla
            </button>
          </form>

          <form id="akis-filter-form" phx-change="filter" class="grid gap-2">
            <label class="text-sm" for="akis-filter-category">Kategori</label>
            <select
              id="akis-filter-category"
              name="kategori"
              class="select select-bordered min-h-11 w-full"
            >
              <option value="">Tüm kategoriler</option>
              <option :for={cat <- Akis.categories()} value={cat} selected={@category == cat}>
                {cat}
              </option>
            </select>
            <label class="text-sm" for="akis-filter-hashtag">Etiket</label>
            <input
              id="akis-filter-hashtag"
              type="search"
              name="etiket"
              value={@hashtag}
              placeholder="#Fikri"
              class="input input-bordered min-h-11 w-full"
            />
            <label class="text-sm" for="akis-filter-sort">Sıra</label>
            <select id="akis-filter-sort" name="sira" class="select select-bordered min-h-11 w-full">
              <option value="yeni" selected={@sort == "yeni"}>Yeni</option>
              <option value="oylar" selected={@sort == "oylar"}>En Çok Oy Alan</option>
            </select>
          </form>
        </div>

        <div
          :if={@cards_empty?}
          id="akis-empty"
          class="flex flex-col items-center gap-2 py-10 text-center text-sm opacity-80"
        >
          <p :if={@tab == "benim"}>Henüz kart yok. Bir bağlantı pinleyin veya kaynak ekleyin.</p>
          <p :if={@tab == "ortak"}>Ortak Akış boş. Bir fikir yayınlayın veya kişisel kartı açın.</p>
        </div>

        <div id="akis-cards" phx-update="stream" class="ntg-akis-feed">
          <article
            :for={{dom_id, card} <- @streams.cards}
            id={dom_id}
            class="ntg-pin-card ntg-feed-card"
          >
            <div class="ntg-pin-cover" style={"background: #{cover(card)}"}>
              <img
                :if={card.image_url}
                src={card.image_url}
                alt=""
                class="ntg-pin-img"
              />
              <span :if={!card.image_url} class="ntg-pin-initial">
                {String.first(card.title || "?") || "?"}
              </span>
            </div>
            <div class="ntg-pin-body">
              <p class="text-xs opacity-60">
                {card.domain || card.source}
                <%= if card.author do %>
                  · {card.author}
                <% end %>
                · {card.category}
              </p>
              <p class="mt-1 line-clamp-2 text-sm font-semibold leading-snug">{card.title}</p>
              <p :if={card.body not in [nil, ""]} class="mt-1 line-clamp-3 text-xs opacity-70">
                {card.body}
              </p>
              <div :if={card.tags not in [nil, ""]} class="mt-2 flex flex-wrap gap-1">
                <span class="ntg-tag-chip">{card.tags}</span>
              </div>
              <div
                :for={ann <- card.annotations}
                id={"akis-ann-#{ann.id}"}
                class="mt-2 rounded-lg bg-base-200 px-2 py-1 text-xs"
              >
                {ann.body}
              </div>
              <a
                :if={card.url}
                id={"akis-open-#{card.kind}-#{card.record_id}"}
                href={card.url}
                target="_blank"
                rel="noopener noreferrer"
                class="mt-2 inline-block text-xs text-primary"
              >
                Kaynağı aç
              </a>
            </div>

            <div id={"akis-actions-#{card.kind}-#{card.record_id}"} class="ntg-feed-actions">
              <button
                id={"akis-vote-#{card.kind}-#{card.record_id}"}
                type="button"
                class={["ntg-feed-action", card.voted? && "is-on"]}
                phx-click="vote"
                phx-value-kind={card.kind}
                phx-value-id={card.record_id}
              >
                Oyla · {card.vote_count}
              </button>
              <button
                id={"akis-note-#{card.kind}-#{card.record_id}"}
                type="button"
                class="ntg-feed-action"
                phx-click="open_note"
                phx-value-id={card.stream_id}
                phx-value-kind={card.kind}
                phx-value-card_id={card.record_id}
              >
                Üzerine not al
              </button>
              <button
                id={"akis-pin-#{card.kind}-#{card.record_id}"}
                type="button"
                class="ntg-feed-action"
                phx-click="pin_self"
                phx-value-kind={card.kind}
                phx-value-id={card.record_id}
              >
                Kendime pinle
              </button>
              <button
                id={"akis-send-#{card.kind}-#{card.record_id}"}
                type="button"
                class="ntg-feed-action"
                phx-click="open_send"
                phx-value-kind={card.kind}
                phx-value-id={card.record_id}
              >
                Arkadaşıma gönder
              </button>
            </div>

            <div :if={@tab == "benim"} class="px-3 pb-3">
              <button
                id={"akis-publish-#{card.record_id}"}
                type="button"
                class="btn btn-ghost btn-sm min-h-11 w-full"
                phx-click="toggle_publish"
                phx-value-kind="item"
                phx-value-id={card.record_id}
              >
                {if card.published?, do: "Yayından kaldır", else: "Ortak Akışta Yayınla"}
              </button>
            </div>
            <div :if={@tab == "ortak" and card[:mine?]} class="px-3 pb-3">
              <button
                id={"akis-unpublish-#{card.record_id}"}
                type="button"
                class="btn btn-ghost btn-sm min-h-11 w-full"
                phx-click="unpublish_post"
                phx-value-id={card.record_id}
              >
                Yayından kaldır
              </button>
            </div>

            <div
              :if={@open_note_id == card.stream_id}
              id="akis-note-sheet"
              class="grid gap-2 px-3 pb-3"
            >
              <.form
                for={@note_form}
                id={"akis-note-form-#{card.kind}-#{card.record_id}"}
                phx-submit="save_note"
                class="grid gap-2"
              >
                <input type="hidden" name="kind" value={card.kind} />
                <input type="hidden" name="card_id" value={card.record_id} />
                <.input
                  field={@note_form[:body]}
                  type="textarea"
                  label="Üzerine not"
                  class="textarea textarea-bordered min-h-24 w-full"
                />
                <button
                  id={"akis-note-save-#{card.kind}-#{card.record_id}"}
                  type="submit"
                  class="btn btn-primary min-h-11"
                >
                  Notu kaydet
                </button>
              </.form>
            </div>

            <div
              :if={@open_send_id == card.stream_id}
              id="akis-send-sheet"
              class="grid gap-2 px-3 pb-3"
            >
              <form
                id={"akis-peer-search-#{card.kind}-#{card.record_id}"}
                phx-change="search_peer"
              >
                <input
                  id={"akis-peer-query-#{card.kind}-#{card.record_id}"}
                  type="search"
                  name="q"
                  value={@peer_query}
                  placeholder="Arkadaş e-posta ara"
                  class="input input-bordered min-h-11 w-full"
                />
              </form>
              <.form
                for={@send_form}
                id={"akis-send-form-#{card.kind}-#{card.record_id}"}
                phx-submit="send_friend"
                class="grid gap-2"
              >
                <input type="hidden" name="kind" value={card.kind} />
                <input type="hidden" name="card_id" value={card.record_id} />
                <select
                  id={"akis-peer-#{card.kind}-#{card.record_id}"}
                  name="send[peer_id]"
                  class="select select-bordered min-h-11 w-full"
                >
                  <option value="">Kişi seç</option>
                  <option :for={peer <- @peers} value={peer.id}>{peer.email}</option>
                </select>
                <.input
                  field={@send_form[:note]}
                  label="Kısa not (isteğe bağlı)"
                  class="input input-bordered min-h-11 w-full"
                />
                <button
                  id={"akis-send-submit-#{card.kind}-#{card.record_id}"}
                  type="submit"
                  class="btn btn-primary min-h-11"
                >
                  Gönder
                </button>
              </.form>
              <button
                id={"akis-copy-#{card.kind}-#{card.record_id}"}
                type="button"
                class="btn btn-outline min-h-11"
                phx-click="copy_link"
                phx-value-url={card.url || "/admin/notingen/akis?tab=ortak"}
              >
                Bağlantıyı göster
              </button>
              <input
                :if={@share_url}
                id="akis-share-url"
                class="input input-bordered min-h-11 w-full text-xs"
                readonly
                value={@share_url}
              />
            </div>
          </article>
        </div>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp cover(card) do
    EAnyPanel.LinkPreview.accent_for_card(card.title, card.domain, card.url)
  end
end
