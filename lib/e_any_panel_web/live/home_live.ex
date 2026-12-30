defmodule EAnyPanelWeb.HomeLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.{
    Blog,
    Capabilities,
    Cards,
    Content,
    Domains,
    GuestApprovals,
    Hub,
    Inbox,
    Notes.MdMirror,
    Infra,
    LinkPreview,
    LiveTriggers,
    LocalTime,
    Messaging,
    PersonalPasswords,
    Prices,
    Sharing,
    Social,
    TestWizards,
    VaultRequests
  }

  alias EAnyPanel.Domains.Import

  alias EAnyPanel.Content.{CaseTrack, Migrate, Templates}

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    if personal_toolkit_allowed?(user) do
      if connected?(socket) do
        Content.ensure_builtins!()
        Migrate.run_for_user(user.id)
        Phoenix.PubSub.subscribe(EAnyPanel.PubSub, "notingen:notes:#{user.id}")
      end

      {:ok,
       socket
       |> assign(
         current_scope: %{user: user},
         page_title: gettext("Notes"),
         query: "",
         note: nil,
         view: "all",
         view_blocks: [],
         templates: Templates.list(user.id),
         editor_status: "",
         import_open?: false,
         share_confirm: nil,
         share_sheet_open?: false,
         note_menu_open?: false,
         note_menu_id: nil,
         md_mirror_open?: false,
         md_mirror_laptop: nil,
         action_note: nil,
         link_cards: [],
         note_has_password?: false,
         device_count: 0,
         draft_url: "",
         draft_title: "",
         share_captured?: false,
         send_peers: [],
         peer_query: "",
         inbox: Inbox.summary(user.id),
         pending_deploy_count: pending_deploy_count(user),
         wizard_banner: wizard_banner(user.id),
         futbol_reminder: EAnyPanel.SkillPath.due_futbol_reminder(user.id),
         domain: nil,
         domains: [],
         domain_filter: "all",
         domain_import?: false,
         domain_preview: nil,
         domain_accounts: [],
         domain_hosts: [],
         domain_passwords: [],
         caps: capability_flags(user.id),
         guest_share_url: nil,
         note_blocks: [],
         save_conflict: nil,
         note_revisions: [],
         case_track?: false,
         blog_site: nil,
         blog_post: nil,
         blog_media: [],
         blog_marks: %{},
         publish_sheet: nil,
         publish_busy?: false,
         publish_notice: nil,
         publish_undo: nil,
         revert_undo: nil,
         publish_filter: "all",
         notes_limit: 40,
         notes_more?: false,
         publish_preview: nil,
         delete_confirm?: false
       )
       |> allow_upload(:blog_media,
         accept: :any,
         max_entries: 8,
         max_file_size: 50_000_000
       )
       |> load_notes()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
       |> redirect(to: "/admin/dashboard")}
    end
  end

  defp personal_toolkit_allowed?(user), do: EAnyPanel.Accounts.personal_workspace?(user)

  defp visibility_label("public"), do: "Açık"
  defp visibility_label("followers"), do: "Takipçiler"
  defp visibility_label(_), do: "Gizli"

  defp wizard_banner(user_id) do
    case TestWizards.current_wizard() do
      nil ->
        nil

      wizard ->
        progress = TestWizards.progress(user_id, wizard)

        if progress.complete? do
          nil
        else
          %{
            version: wizard.version,
            title: wizard.title,
            remaining: progress.remaining,
            total: progress.total,
            href: "/admin/notingen/deneme/#{wizard.version}"
          }
        end
    end
  end

  def handle_params(%{"id" => id}, _uri, socket) do
    user_id = socket.assigns.current_user.id

    case Hub.get(user_id, id) do
      nil ->
        {:noreply,
         socket
         |> put_flash(:error, gettext("Note not found."))
         |> push_navigate(to: ~p"/admin/notingen")}

      note ->
        {:noreply, open_note(socket, user_id, note)}
    end
  end

  def handle_params(params, _uri, socket) do
    view = Content.normalize_view(Map.get(params, "view", "all"))

    # Ctrl+K `#tag` navigates here with ?tag= — set search query from it.
    query =
      case Map.fetch(params, "tag") do
        {:ok, tag} -> tag |> to_string() |> String.trim()
        :error -> socket.assigns[:query] || ""
      end

    {:noreply,
     socket
     |> assign(
       note: nil,
       action_note: nil,
       md_mirror_open?: false,
       view: view,
       query: query,
       page_title: view_title(view),
       draft_url: params["url"] || "",
       draft_title: params["title"] || "",
       domain: nil,
       domain_filter: params["filtre"] || "all",
       domain_import?: params["ice"] in ["1", "true"],
       domain_preview: socket.assigns[:domain_preview],
       blog_site: Blog.get_site_for_user(socket.assigns.current_user.id)
     )
     |> load_notes()
     |> load_view()
     |> load_inbox()
     |> assign(:pending_deploy_count, pending_deploy_count(socket.assigns.current_user))
     |> assign(
       :futbol_reminder,
       EAnyPanel.SkillPath.due_futbol_reminder(socket.assigns.current_user.id)
     )
     |> maybe_capture_share(params)}
  end

  def handle_info({:note_extras, note_id}, socket) do
    note = socket.assigns[:note]
    user_id = socket.assigns.current_user.id

    if note && note.id == note_id do
      {:noreply,
       assign(socket,
         note_has_password?: note_has_password?(user_id, note.id),
         link_cards: safe_link_cards(note.body || ""),
         blog_marks: Blog.marks_for_user(user_id),
         blog_media: Blog.Media.list_for_note(user_id, note.id),
         note_blocks: Content.list_blocks(user_id, note.id),
         note_revisions: Hub.list_revisions(user_id, note.id)
       )}
    else
      {:noreply, socket}
    end
  end

  def handle_info({:note_changed, note_id, rev, from}, socket) do
    note = socket.assigns[:note]

    cond do
      from == self() ->
        {:noreply, socket}

      note && note.id == note_id && (note.rev || 1) != rev ->
        current = Hub.get(socket.assigns.current_user.id, note_id)

        {:noreply,
         socket
         |> assign(
           note: current || note,
           blog_post:
             current && Blog.published_post_for_note(socket.assigns.current_user.id, note_id),
           editor_status: "conflict",
           save_conflict:
             current && %{server: current, local_body: note.body, local_title: note.title}
         )
         |> push_event("note-editor:conflict", %{rev: rev, body: (current && current.body) || ""})}

      true ->
        {:noreply, load_notes(socket)}
    end
  end

  def handle_event("notes_more", _, socket) do
    {:noreply,
     socket |> assign(:notes_limit, (socket.assigns[:notes_limit] || 40) + 40) |> load_notes()}
  end

  def handle_event("search", %{"q" => query}, socket) do
    {:noreply, socket |> assign(:query, query) |> load_notes() |> load_view()}
  end

  def handle_event("set_view", %{"view" => view}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen?view=#{view}")}
  end

  def handle_event("new", _, socket) do
    {:ok, note} =
      Content.create_page(socket.assigns.current_user.id, %{"title" => untitled_title()})

    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{note.id}")}
  end

  def handle_event("quick_capture", %{"body" => body}, socket) do
    body = body |> to_string() |> String.trim()

    if body == "" do
      {:noreply, socket}
    else
      title = note_title(untitled_title(), body)

      {:ok, note} =
        Content.create_page(socket.assigns.current_user.id, %{"title" => title})

      {:ok, _} =
        Hub.save(socket.assigns.current_user.id, note.id, %{
          "kind" => "note",
          "title" => title,
          "body" => body,
          "status" => "open"
        })

      {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{note.id}")}
    end
  end

  def handle_event("new_from_template", %{"slug" => slug}, socket) do
    {:ok, note} = Content.create_from_template(socket.assigns.current_user.id, slug)
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{note.id}")}
  end

  def handle_event("toggle_block", %{"id" => id}, socket) do
    blocks =
      Enum.map(socket.assigns.view_blocks, fn block ->
        if to_string(block.id) == to_string(id) do
          %{block | checked: !block.checked}
        else
          block
        end
      end)

    socket = assign(socket, :view_blocks, blocks)

    case Content.toggle_block(socket.assigns.current_user.id, id) do
      {:ok, _} -> {:noreply, socket}
      _ -> {:noreply, load_view(socket)}
    end
  end

  def handle_event("open", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/n/#{id}")}
  end

  def handle_event("back", _, socket) do
    if socket.assigns[:publish_sheet] do
      {:noreply, assign(socket, publish_sheet: nil, publish_notice: nil)}
    else
      back_to_list(socket)
    end
  end

  defp back_to_list(socket) do
    to =
      if socket.assigns[:domain] do
        ~p"/admin/notingen?view=domains"
      else
        ~p"/admin/notingen"
      end

    {:noreply, push_patch(socket, to: to)}
  end

  def handle_event("autosave_note", %{"body" => body} = params, socket) do
    note = socket.assigns.note

    if note do
      incoming = Map.get(params, "title", note.title)
      stored = note.title |> to_string()
      cleaned_stored = EAnyPanel.Blog.Html.clean_public_title(stored)

      title =
        if is_binary(incoming) and String.trim(incoming) == cleaned_stored and stored != cleaned_stored do
          stored
        else
          incoming
          |> note_title(body)
          |> EAnyPanel.Blog.Html.clean_public_title()
        end

      save_note_body(socket, note, title, body || "", params["expected_rev"] || params["rev"])
    else
      {:noreply, socket}
    end
  end

  def handle_event("retry_note_save", params, socket) do
    handle_event("autosave_note", params, socket)
  end

  def handle_event("resolve_note_conflict", %{"choice" => "server"}, socket) do
    case socket.assigns.save_conflict do
      %{server: server} ->
        {:noreply,
         socket
         |> assign(
           note: server,
           save_conflict: nil,
           editor_status: "saved",
           page_title: server.title,
           note_revisions: Hub.list_revisions(socket.assigns.current_user.id, server.id),
           case_track?: CaseTrack.tracked?(server)
         )
         |> push_event("note-editor:set", %{
           markdown: server.body || "",
           rev: server.rev || 1,
           force: true
         })
         |> push_event("note-editor:saved", %{saved: true, rev: server.rev || 1})}

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("resolve_note_conflict", %{"choice" => "local"} = params, socket) do
    note = socket.assigns.note
    conflict = socket.assigns.save_conflict

    if note && conflict do
      body = params["body"] || conflict.local_body || ""
      title = params["title"] || conflict.local_title || note.title

      save_note_body(socket, %{note | rev: conflict.server.rev}, title, body, conflict.server.rev)
    else
      {:noreply, socket}
    end
  end

  def handle_event("restore_note_revision", %{"rev" => rev}, socket) do
    note = socket.assigns.note

    if note do
      case Hub.restore_revision(
             socket.assigns.current_user.id,
             note.id,
             rev,
             note.rev
           ) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(
             note: updated,
             save_conflict: nil,
             editor_status: "saved",
             page_title: updated.title,
             note_revisions: Hub.list_revisions(socket.assigns.current_user.id, updated.id),
             case_track?: CaseTrack.tracked?(updated)
           )
           |> push_event("note-editor:set", %{
             markdown: updated.body || "",
             rev: updated.rev || 1,
             force: true
           })
           |> push_event("note-editor:saved", %{saved: true, rev: updated.rev || 1})
           |> maybe_push_md_mirror(updated)}

        {:error, {:conflict, current}} ->
          {:noreply, put_conflict(socket, current, note.body, note.title)}

        {:error, _} ->
          {:noreply,
           socket
           |> assign(editor_status: "error")
           |> put_flash(:error, gettext("Could not restore that revision."))}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("update_meta", %{"note" => attrs}, socket) do
    note = socket.assigns.note

    if note do
      case Hub.save(socket.assigns.current_user.id, note.id, %{
             "kind" => "note",
             "title" => keep_or_clean_title(attrs["title"] || note.title, note.title),
             "status" => note.status || "open",
             "pinned" => note.pinned,
             "tags" => attrs["tags"] || ""
           }) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(
             note: updated,
             page_title: updated.title,
             editor_status: "saved",
             case_track?: CaseTrack.tracked?(updated)
           )
           |> maybe_push_md_mirror(updated)}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Başlık kaydedilemedi.")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("set_note_status", %{"status" => status}, socket)
      when status in ~w(open waiting done) do
    note = socket.assigns.note

    if note do
      case Hub.save(socket.assigns.current_user.id, note.id, %{
             "kind" => "note",
             "status" => status
           }) do
        {:ok, updated} ->
          {:noreply, assign(socket, note: updated, case_track?: CaseTrack.tracked?(updated))}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, gettext("Status could not be saved."))}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("set_note_source", %{"url" => url}, socket) do
    note = socket.assigns.note

    if note do
      case CaseTrack.normalize_source_url(url) do
        {:ok, safe} ->
          case Hub.save(socket.assigns.current_user.id, note.id, %{
                 "kind" => "note",
                 "url" => safe
               }) do
            {:ok, updated} ->
              {:noreply, assign(socket, note: updated)}

            {:error, _} ->
              {:noreply, put_flash(socket, :error, gettext("Source link could not be saved."))}
          end

        {:error, :secret_url} ->
          {:noreply,
           put_flash(
             socket,
             :error,
             gettext("Do not store passwords, tokens, or activation links.")
           )}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, gettext("Use an http or https link."))}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("toggle_pin", %{"id" => id}, socket) do
    notes =
      Enum.map(socket.assigns[:notes] || [], fn note ->
        if to_string(note.id) == to_string(id), do: %{note | pinned: !note.pinned}, else: note
      end)

    socket = assign(socket, :notes, notes)
    {:ok, _} = Hub.toggle_pin(socket.assigns.current_user.id, id)

    socket =
      if socket.assigns.note && to_string(socket.assigns.note.id) == to_string(id) do
        assign(socket,
          note: Hub.get!(socket.assigns.current_user.id, id),
          note_menu_open?: false,
          action_note: nil
        )
      else
        assign(socket, note_menu_open?: false, note_menu_id: nil, action_note: nil)
      end

    {:noreply, load_notes(socket)}
  end

  def handle_event("open_note_actions", %{"id" => id}, socket) do
    note =
      Enum.find(socket.assigns[:notes] || [], fn n -> to_string(n.id) == to_string(id) end) ||
        Hub.get!(socket.assigns.current_user.id, id)

    {:noreply, assign(socket, action_note: note, note_menu_open?: false, note_menu_id: nil)}
  end

  def handle_event("close_note_actions", _, socket) do
    {:noreply, assign(socket, action_note: nil)}
  end

  def handle_event("create_domain", %{"domain" => attrs}, socket) do
    case Domains.create(socket.assigns.current_user.id, attrs) do
      {:ok, domain} ->
        {:noreply, push_navigate(socket, to: ~p"/admin/notingen/n/#{domain.note_id}")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Domain notu eklenemedi.")}
    end
  end

  def handle_event("domain_save", %{"domain" => attrs}, socket) do
    case Domains.update(socket.assigns.current_user.id, socket.assigns.domain.id, attrs) do
      {:ok, domain} ->
        {:noreply, socket |> assign(:domain, domain) |> put_flash(:info, "Kaydedildi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kaydedilemedi.")}
    end
  end

  def handle_event("domain_check", _, socket) do
    case Domains.check(socket.assigns.current_user.id, socket.assigns.domain.id) do
      {:ok, domain} ->
        {:noreply,
         socket
         |> assign(:domain, domain)
         |> put_flash(:info, "Kontrol bitti. Elle girilen bitiş tarihi değişmedi.")}

      {:error, :rate_limited} ->
        {:noreply, put_flash(socket, :error, "Biraz bekle, kontrol çok sık.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Kontrol yapılamadı.")}
    end
  end

  def handle_event("domain_dns_fetch", _, socket) do
    case Domains.apply_public_dns(socket.assigns.current_user.id, socket.assigns.domain.id) do
      {:ok, _diff} ->
        {:noreply,
         socket
         |> reload_domain()
         |> put_flash(:info, "Public DNS eklendi. Eski kayıtlar silinmedi.")}

      _ ->
        {:noreply, put_flash(socket, :error, "DNS alınamadı.")}
    end
  end

  def handle_event("domain_link_host", %{"host_id" => host_id}, socket) do
    _ = Domains.link_host(socket.assigns.current_user.id, socket.assigns.domain.id, host_id)
    {:noreply, reload_domain(socket)}
  end

  def handle_event("create_account", %{"account" => attrs}, socket) do
    case Domains.create_account(socket.assigns.current_user.id, attrs) do
      {:ok, _} ->
        {:noreply, socket |> load_view() |> put_flash(:info, "Üyelik kaydedildi.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Üyelik eklenemedi.")}
    end
  end

  def handle_event("preview_import", %{"inventory" => %{"text" => text}}, socket) do
    case Import.preview(socket.assigns.current_user.id, "envanter.csv", text) do
      {:ok, preview} -> {:noreply, assign(socket, :domain_preview, preview)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Dosya okunamadı.")}
    end
  end

  def handle_event("confirm_import", _, socket) do
    rows = Enum.filter(socket.assigns.domain_preview || [], &(&1.valid? and not &1.duplicate?))
    result = Domains.import_rows(socket.assigns.current_user.id, rows)

    {:noreply,
     socket
     |> assign(:domain_preview, nil)
     |> put_flash(:info, "#{result.created} kayıt eklendi, #{result.skipped} atlandı.")
     |> push_patch(to: ~p"/admin/notingen?view=domains")}
  end

  def handle_event("delete_note", %{"id" => id}, socket) do
    published? = Blog.published_post_for_note(socket.assigns.current_user.id, id)
    Hub.delete(socket.assigns.current_user.id, id)

    message =
      if published?, do: "Not silindi. Yayındaki yazı da kalktı.", else: "Not silindi."

    {:noreply,
     socket
     |> put_flash(:info, message)
     |> push_navigate(to: ~p"/admin/notingen")}
  end

  def handle_event("toggle_import", _, socket) do
    {:noreply, assign(socket, import_open?: !socket.assigns.import_open?)}
  end

  def handle_event("open_share_sheet", _, socket) do
    peers = Messaging.searchable_peers(socket.assigns.current_user.id, "")

    {:noreply,
     assign(socket,
       share_sheet_open?: true,
       note_menu_open?: false,
       send_peers: peers,
       peer_query: ""
     )}
  end

  def handle_event("close_share_sheet", _, socket) do
    {:noreply, assign(socket, share_sheet_open?: false, share_confirm: nil, peer_query: "")}
  end

  def handle_event("peer_search", %{"q" => query}, socket) do
    peers = Messaging.searchable_peers(socket.assigns.current_user.id, query)
    {:noreply, assign(socket, peer_query: query, send_peers: peers)}
  end

  def handle_event("send_note_message", %{"peer_id" => peer_id}, socket) do
    user_id = socket.assigns.current_user.id
    note = socket.assigns.note

    cond do
      is_nil(note) ->
        {:noreply, put_flash(socket, :error, "Not bulunamadı.")}

      not Cards.shareable?(user_id, note.id) ->
        {:noreply,
         put_flash(socket, :error, "Şifre bloğu mesaja eklenemez. Şifre gönder kullanın.")}

      true ->
        peer_id = String.to_integer(to_string(peer_id))

        with {:ok, conv} <- Messaging.ensure_direct(user_id, peer_id),
             {:ok, card} <- Cards.read(user_id, note.id),
             {:ok, _msg, _} <-
               Messaging.send_card_message(user_id, conv.id, %{
                 body: "Not: #{card.title}",
                 attachment_type: "hub_entry",
                 attachment_id: note.id
               }) do
          {:noreply,
           socket
           |> assign(share_sheet_open?: false)
           |> put_flash(:info, "Not mesaja kart olarak gönderildi.")
           |> push_navigate(to: ~p"/admin/messages/#{conv.id}")}
        else
          {:error, :password_not_shareable} ->
            {:noreply, put_flash(socket, :error, "Şifre içeren içerik mesaja gidemez.")}

          _ ->
            {:noreply, put_flash(socket, :error, "Mesaja gönderilemedi.")}
        end
    end
  end

  def handle_event("send_password_approval", _, socket) do
    user_id = socket.assigns.current_user.id
    note = socket.assigns.note

    case password_block_attrs(user_id, note && note.id) do
      nil ->
        {:noreply,
         put_flash(socket, :error, "Bu notta şifre bloğu yok. Önce şifre bloğu ekleyin.")}

      attrs ->
        item_id = attrs["personal_password_id"]
        title = blank_str(attrs["title"]) || note.title || "Şifre"

        case VaultRequests.create(
               user_id,
               %{
                 "item_kind" => "password",
                 "item_id" => item_id && to_string(item_id),
                 "item" => title,
                 "purpose" => "Notingen notundan şifre gönderimi",
                 "scope" => "reveal",
                 "source_system" => "manual",
                 "source_ref" => to_string(note.id),
                 "device_only" => attrs["device_only"] == true
               },
               %{"agent_name" => "notingen-ui", "tool" => "home_live"}
             ) do
          {:ok, _req} ->
            {:noreply,
             socket
             |> assign(share_sheet_open?: false)
             |> put_flash(:info, "Şifre onayı oluşturuldu.")
             |> push_navigate(to: ~p"/admin/approvals")}

          {:error, :missing_item} ->
            {:noreply,
             put_flash(
               socket,
               :error,
               "Şifre bloğunu bir kasa kaydına bağlayın, sonra tekrar deneyin."
             )}

          {:error, _} ->
            {:noreply, put_flash(socket, :error, "Onay isteği oluşturulamadı.")}
        end
    end
  end

  def handle_event("capture_paste", %{"text" => text}, socket) do
    url = String.trim(to_string(text || ""))

    if String.match?(url, ~r/^https?:\/\/\S+$/i) do
      case Content.add_link_block(socket.assigns.current_user.id, %{
             "url" => url,
             "title" => url
           }) do
        {:ok, _} ->
          {:noreply,
           socket
           |> load_view()
           |> load_inbox()
           |> put_flash(:info, "Bağlantı yakalandı")
           |> push_patch(to: ~p"/admin/notingen?view=links")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Bağlantı kaydedilemedi.")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("toggle_note_menu", params, socket) do
    id = Map.get(params, "id")

    open? =
      cond do
        is_nil(id) -> !socket.assigns.note_menu_open?
        socket.assigns.note_menu_id == id and socket.assigns.note_menu_open? -> false
        true -> true
      end

    {:noreply, assign(socket, note_menu_open?: open?, note_menu_id: id)}
  end

  def handle_event("close_note_menu", _, socket) do
    {:noreply, assign(socket, note_menu_open?: false, note_menu_id: nil)}
  end

  def handle_event("open_md_mirror", _, socket) do
    {:noreply, assign(socket, md_mirror_open?: true, note_menu_open?: false)}
  end

  def handle_event("close_md_mirror", _, socket) do
    {:noreply, assign(socket, md_mirror_open?: false)}
  end

  def handle_event("set_md_mirror", params, socket) do
    note = socket.assigns.note
    enabled? = params["enabled"] in ["true", "1", true]
    folder = params["folder"] || note.md_folder || "notlar"

    case MdMirror.set(socket.assigns.current_user.id, note.id, enabled?, folder) do
      {:ok, updated} ->
        {:noreply,
         socket
         |> assign(note: updated, md_mirror_open?: true)
         |> put_flash(
           :info,
           if(enabled?,
             do: "MD kopyası açık. Sunucuya yazıldı; laptop için klasör seçin.",
             else: "MD kopyası kapatıldı."
           )
         )
         |> maybe_push_md_mirror(updated)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "MD kopyası kaydedilemedi.")}
    end
  end

  def handle_event("md_mirror_laptop", %{"ok" => true} = params, socket) do
    picked? = params["picked"] in [true, "true"]

    msg =
      if picked? do
        "Laptop klasörü seçildi. Açık MD kopyası oraya da yazılır."
      else
        "Laptop MD kopyası yazıldı."
      end

    socket =
      socket
      |> assign(md_mirror_laptop: :ok)
      |> put_flash(:info, msg)

    socket =
      if picked? do
        maybe_push_md_mirror(socket, socket.assigns.note)
      else
        socket
      end

    {:noreply, socket}
  end

  def handle_event("md_mirror_laptop", %{"reason" => "folder"}, socket) do
    {:noreply,
     socket
     |> assign(md_mirror_laptop: :folder)
     |> put_flash(:info, "Sunucu kopyası hazır. Laptop için klasör seçin veya MD indirin.")}
  end

  def handle_event("md_mirror_laptop", %{"reason" => "unsupported"}, socket) do
    {:noreply,
     socket
     |> assign(md_mirror_laptop: :unsupported)
     |> put_flash(:info, "Bu tarayıcı klasör yazamaz. MD indir ile laptop kopyası alın.")}
  end

  def handle_event("md_mirror_laptop", _, socket) do
    {:noreply,
     socket
     |> assign(md_mirror_laptop: :error)
     |> put_flash(:error, "Laptop MD kopyası yazılamadı. MD indir kullanın.")}
  end

  def handle_event("validate_blog_media", _params, socket), do: {:noreply, socket}

  def handle_event("save_blog_media", _params, socket) do
    user_id = socket.assigns.current_user.id
    note = socket.assigns.note

    results =
      consume_uploaded_entries(socket, :blog_media, fn %{path: path}, entry ->
        bytes = File.read!(path)

        {:ok,
         Blog.Media.store(user_id, note.id, entry.client_name, bytes,
           content_type: entry.client_type
         )}
      end)

    failed =
      Enum.any?(results, fn
        {:ok, _} -> false
        _ -> true
      end)

    socket =
      socket
      |> assign(blog_media: Blog.Media.list_for_note(user_id, note.id))
      |> then(fn s ->
        if failed,
          do: put_flash(s, :error, "Bazı dosyalar eklenemedi. Biçim ve boyut sınırına bak."),
          else: put_flash(s, :info, "Medya eklendi.")
      end)

    {:noreply, socket}
  end

  def handle_event("open_publish_sheet", _params, socket) do
    {:noreply, open_publish_sheet(socket)}
  end

  def handle_event("close_publish_sheet", _params, socket) do
    {:noreply, assign(socket, publish_sheet: nil)}
  end

  def handle_event("publish_blog", params, socket) do
    publish_now(socket, params, :publish)
  end

  def handle_event("update_blog", _params, socket) do
    publish_now(socket, %{}, :update)
  end

  def handle_event("claim_blog_handle", %{"handle" => handle}, socket) do
    case Blog.activate(socket.assigns.current_user, handle) do
      {:ok, site} ->
        {:noreply, socket |> assign(blog_site: site) |> open_publish_sheet()}

      {:error, _} ->
        {:noreply, assign(socket, publish_notice: "Bu adres alınamadı. Başka bir adres dene.")}
    end
  end

  def handle_event("unpublish_blog", _params, socket) do
    if socket.assigns.publish_busy? do
      {:noreply, socket}
    else
      case Blog.unpublish(socket.assigns.current_user, socket.assigns.note.id) do
        {:ok, post} ->
          {:noreply,
           socket
           |> assign(
             blog_post: nil,
             publish_sheet: nil,
             publish_notice: "Yayından kaldırıldı. Notun duruyor.",
             publish_undo: post,
             publish_busy?: false
           )
           |> broadcast_note()
           |> load_notes()}

        {:error, _} ->
          {:noreply, assign(socket, publish_notice: "Kaldırılamadı. Bağlantıyı kontrol et.")}
      end
    end
  end

  def handle_event("undo_unpublish", _params, socket) do
    case Blog.restore_unpublished(socket.assigns.current_user, socket.assigns.note.id) do
      {:ok, post} ->
        {:noreply,
         socket
         |> assign(
           blog_post: post,
           publish_sheet: "live",
           publish_notice: "Yayın geri geldi.",
           publish_undo: nil
         )
         |> load_notes()
         |> broadcast_note()}

      {:error, _} ->
        {:noreply, assign(socket, publish_notice: "Geri alınamadı.")}
    end
  end

  def handle_event("revert_published", _params, socket) do
    post = socket.assigns.blog_post
    note = socket.assigns.note

    if post do
      undo = %{body: note.body, title: note.title}

      case Hub.save(socket.assigns.current_user.id, note.id, %{
             "kind" => "note",
             "title" => post.title,
             "body" => post.body_text || "",
             "status" => note.status || "open",
             "pinned" => note.pinned,
             "tags" => note.tags || "",
             "expected_rev" => note.rev
           }) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(
             note: updated,
             revert_undo: undo,
             publish_notice: "Yayındaki metin geri geldi."
           )
           |> push_event("note-editor:set", %{
             markdown: updated.body || "",
             rev: updated.rev || 1,
             force: true
           })}

        {:error, _} ->
          {:noreply, assign(socket, publish_notice: "Geri alınamadı. Notun duruyor.")}
      end
    else
      {:noreply, socket}
    end
  end

  def handle_event("undo_revert", _params, socket) do
    case socket.assigns.revert_undo do
      %{body: body, title: title} ->
        note = socket.assigns.note

        case Hub.save(socket.assigns.current_user.id, note.id, %{
               "kind" => "note",
               "title" => title,
               "body" => body || "",
               "status" => note.status || "open",
               "pinned" => note.pinned,
               "tags" => note.tags || "",
               "expected_rev" => note.rev
             }) do
          {:ok, updated} ->
            {:noreply,
             socket
             |> assign(
               note: updated,
               revert_undo: nil,
               publish_notice: "Senin metnin geri geldi."
             )
             |> push_event("note-editor:set", %{
               markdown: updated.body || "",
               rev: updated.rev || 1,
               force: true
             })}

          {:error, _} ->
            {:noreply, assign(socket, publish_notice: "Geri alınamadı.")}
        end

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("set_publish_filter", %{"filter" => filter}, socket)
      when filter in ~w(all draft live) do
    {:noreply, socket |> assign(publish_filter: filter) |> load_notes()}
  end

  def handle_event("ask_delete_note", _params, socket) do
    {:noreply, assign(socket, delete_confirm?: true, note_menu_open?: false)}
  end

  def handle_event("cancel_delete_note", _params, socket) do
    {:noreply, assign(socket, delete_confirm?: false)}
  end

  def handle_event("ask_share", %{"visibility" => visibility}, socket)
      when visibility in ~w(followers public) do
    note = socket.assigns.note

    if socket.assigns[:note_has_password?] ||
         note_has_password?(socket.assigns.current_user.id, note.id) do
      {:noreply, put_flash(socket, :error, "Şifre bloğu içeren notlar paylaşılamaz.")}
    else
      audience =
        case visibility do
          "public" -> "Herkese açık bağlantı (internet)"
          "followers" -> "Yalnızca sizi takip edenler"
        end

      {:noreply,
       assign(socket,
         share_confirm: %{visibility: visibility, audience: audience, id: note.id},
         share_sheet_open?: true
       )}
    end
  end

  def handle_event("cancel_share", _, socket),
    do: {:noreply, assign(socket, share_confirm: nil)}

  def handle_event("confirm_share", _, socket) do
    %{visibility: visibility, id: id} = socket.assigns.share_confirm

    case Sharing.share_note!(socket.assigns.current_user, id, visibility, true) do
      {:ok, note} ->
        _ = Social.publish_from_note!(socket.assigns.current_user, note.id)

        {:noreply,
         socket
         |> assign(note: note, share_confirm: nil, share_sheet_open?: false)
         |> put_flash(:info, "Paylaşım açıldı. İstediğiniz zaman geri alabilirsiniz.")
         |> load_notes()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Paylaşılamadı.")}
    end
  end

  def handle_event("unshare", _, socket) do
    {:ok, note} = Sharing.unshare_note!(socket.assigns.current_user, socket.assigns.note.id)
    Social.revoke_for_note!(socket.assigns.current_user, note.id)

    {:noreply,
     socket
     |> assign(note: note, share_sheet_open?: false)
     |> put_flash(:info, "Paylaşım kapatıldı.")
     |> load_notes()}
  end

  def handle_event("add_due_todo", %{"text" => text}, socket) do
    due = LocalTime.end_of_today_utc()
    {:ok, _} = Content.add_todo(socket.assigns.current_user.id, text || gettext("Todo"), due)
    {:noreply, socket |> load_view() |> put_flash(:info, gettext("Reminder added"))}
  end

  def handle_event("add_shopping_item", %{"text" => text, "quantity" => qty}, socket) do
    text = String.trim(to_string(text || ""))

    if text == "" do
      {:noreply, put_flash(socket, :error, "Ürün adı gerekli")}
    else
      {:ok, _} = Content.add_shopping_item(socket.assigns.current_user.id, text, qty || "1")
      {:noreply, socket |> load_view() |> put_flash(:info, "Alışverişe eklendi")}
    end
  end

  def handle_event("add_link", %{"url" => url} = params, socket) do
    url = String.trim(to_string(url || ""))

    if url == "" do
      {:noreply, put_flash(socket, :error, "URL gerekli")}
    else
      {:ok, _} =
        Content.add_link_block(socket.assigns.current_user.id, %{
          "url" => url,
          "title" => params["title"] || url
        })

      {:noreply,
       socket
       |> assign(draft_url: "", draft_title: "")
       |> load_view()
       |> put_flash(:info, "Bağlantı kaydedildi")}
    end
  end

  def handle_event("add_price", %{"url" => url} = params, socket) do
    url = String.trim(to_string(url || ""))
    title = String.trim(to_string(params["title"] || ""))

    if url == "" do
      {:noreply, put_flash(socket, :error, "Ürün URL gerekli")}
    else
      case Prices.create(socket.assigns.current_user.id, %{
             "url" => url,
             "title" => if(title == "", do: url, else: title),
             "target_price" => params["target_price"],
             "currency" => params["currency"] || "TRY"
           }) do
        {:ok, product} ->
          _ = Content.add_price_watch(socket.assigns.current_user.id, product)

          {:noreply,
           socket
           |> assign(draft_url: "", draft_title: "")
           |> load_view()
           |> put_flash(:info, "Fiyat takibi eklendi")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Fiyat eklenemedi")}
      end
    end
  end

  def handle_event("create_guest_share", params, socket) do
    user_id = socket.assigns.current_user.id
    note = socket.assigns.note
    share_params = Map.get(params, "guest_share") || %{}

    case GuestApprovals.create_share(user_id, note.id, share_params) do
      {:ok, _share, raw} ->
        url = EAnyPanelWeb.Endpoint.url() <> "/g/" <> raw
        {:noreply, assign(socket, guest_share_url: url)}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Misafir linki oluşturulamadı: #{inspect(reason)}")}
    end
  end

  def handle_event("create_live_trigger", %{"trigger" => params}, socket) do
    user_id = socket.assigns.current_user.id
    note = socket.assigns.note

    case LiveTriggers.create(user_id, note.id, params) do
      {:ok, _} ->
        {:noreply, put_flash(socket, :info, "Canlı kural eklendi")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Kural eklenemedi: #{inspect(reason)}")}
    end
  end

  def handle_event("device_vault_status", _payload, socket), do: {:noreply, socket}

  def handle_event("device_vault_index", %{"count" => count}, socket) do
    {:noreply, assign(socket, device_count: count)}
  end

  def handle_event(
        "import_markdown",
        %{"markdown" => %{"body" => body, "title" => title}},
        socket
      ) do
    body = body |> to_string() |> String.trim()
    title = note_title(title, body)

    if body == "" do
      {:noreply, put_flash(socket, :error, "İçe aktarılacak metin boş.")}
    else
      {:ok, note} =
        Hub.save(socket.assigns.current_user.id, nil, %{
          "kind" => "note",
          "title" => title,
          "body" => body,
          "status" => "open"
        })

      {:noreply,
       socket
       |> assign(import_open?: false)
       |> put_flash(:info, "Not içe aktarıldı.")
       |> push_navigate(to: ~p"/admin/notingen/n/#{note.id}")}
    end
  end

  defp open_note(socket, user_id, note) do
    try do
      domain = Domains.get_by_note(user_id, note.id)
      send(self(), {:note_extras, note.id})

      socket
      |> assign(
        note: note,
        note_has_password?: false,
        blog_site: Blog.get_site_for_user(user_id),
        blog_post: Blog.published_post_for_note(user_id, note.id),
        blog_marks: socket.assigns[:blog_marks] || %{},
        publish_sheet: nil,
        publish_notice: nil,
        publish_undo: nil,
        revert_undo: nil,
        delete_confirm?: false,
        blog_media: [],
        page_title: note.title,
        editor_status: "",
        view: if(domain, do: "domains", else: "all"),
        share_confirm: nil,
        share_sheet_open?: false,
        note_menu_open?: false,
        md_mirror_open?: false,
        action_note: nil,
        link_cards: [],
        domain: domain,
        guest_share_url: nil,
        note_blocks: [],
        caps: capability_flags(user_id),
        save_conflict: nil,
        note_revisions: [],
        case_track?: CaseTrack.tracked?(note)
      )
      |> maybe_load_domain_refs()
      |> push_event("note-editor:set", %{markdown: note.body || "", rev: note.rev || 1})
    rescue
      _ ->
        socket
        |> assign(
          note: note,
          note_has_password?: false,
          page_title: note.title,
          editor_status: "",
          view: "all",
          share_confirm: nil,
          share_sheet_open?: false,
          note_menu_open?: false,
          md_mirror_open?: false,
          action_note: nil,
          link_cards: [],
          domain: nil,
          guest_share_url: nil,
          note_blocks: [],
          caps: capability_flags(user_id),
          save_conflict: nil,
          note_revisions: [],
          case_track?: CaseTrack.tracked?(note)
        )
        |> push_event("note-editor:set", %{markdown: note.body || "", rev: note.rev || 1})
    end
  end

  defp safe_link_cards(body) do
    LinkPreview.cards_from_text(body)
  rescue
    _ -> []
  end

  defp save_note_body(socket, note, title, body, expected_rev) do
    try do
      case Hub.save(socket.assigns.current_user.id, note.id, %{
             "kind" => "note",
             "title" => title,
             "body" => body,
             "status" => note.status || "open",
             "pinned" => note.pinned,
             "tags" => note.tags || "",
             "expected_rev" => expected_rev || note.rev
           }) do
        {:ok, updated} ->
          {:noreply,
           socket
           |> assign(
             note: updated,
             editor_status: "saved",
             page_title: updated.title,
             save_conflict: nil,
             note_revisions: Hub.list_revisions(socket.assigns.current_user.id, updated.id),
             case_track?: CaseTrack.tracked?(updated)
           )
           |> push_event("note-editor:saved", %{saved: true, rev: updated.rev || 1})
           |> maybe_push_md_mirror(updated)
           |> broadcast_note()}

        {:error, {:conflict, current}} ->
          {:noreply, put_conflict(socket, current, body, title)}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply,
           socket
           |> assign(editor_status: "error")
           |> push_event("note-editor:save-failed", %{
             reason: changeset_reason(changeset)
           })}

        {:error, _} ->
          {:noreply,
           socket
           |> assign(editor_status: "error")
           |> push_event("note-editor:save-failed", %{reason: "save_failed"})}
      end
    rescue
      _ ->
        {:noreply,
         socket
         |> assign(editor_status: "error")
         |> push_event("note-editor:save-failed", %{reason: "save_failed"})}
    end
  end

  defp put_conflict(socket, current, local_body, local_title) do
    socket
    |> assign(
      editor_status: "conflict",
      save_conflict: %{
        server: current,
        local_body: local_body,
        local_title: local_title
      }
    )
    |> push_event("note-editor:conflict", %{
      rev: current.rev || 1,
      body: current.body || ""
    })
  end

  defp changeset_reason(changeset) do
    cond do
      Keyword.has_key?(changeset.errors, :body) -> "too_long"
      true -> "invalid"
    end
  end

  defp open_publish_sheet(socket) do
    note = socket.assigns.note
    user = socket.assigns.current_user
    preview = Blog.preview(user, note)
    site = Blog.get_site_for_user(user.id)
    post = Blog.published_post_for_note(user.id, note.id)

    sheet =
      cond do
        socket.assigns.note_has_password? -> "blocked"
        preview.empty? -> "empty"
        is_nil(site) -> "address"
        post && Blog.stale?(post, note) -> "stale"
        post -> "live"
        true -> "draft"
      end

    assign(socket,
      blog_site: site,
      blog_post: post,
      publish_preview: preview,
      publish_sheet: sheet,
      publish_notice: nil,
      publish_busy?: false
    )
  end

  defp publish_now(socket, params, kind) do
    if socket.assigns.publish_busy? do
      {:noreply, socket}
    else
      socket = assign(socket, publish_busy?: true)

      case Blog.publish(socket.assigns.current_user, socket.assigns.note.id, params) do
        {:ok, post} ->
          notice = if kind == :update, do: "Güncellendi", else: nil

          {:noreply,
           socket
           |> assign(
             blog_post: post,
             publish_sheet: if(kind == :update, do: "updated", else: "success"),
             publish_notice: notice,
             publish_busy?: false,
             publish_undo: nil
           )
           |> load_notes()
           |> broadcast_note()}

        {:error, :no_blog} ->
          {:noreply, assign(socket, publish_sheet: "address", publish_busy?: false)}

        {:error, :empty} ->
          {:noreply, assign(socket, publish_sheet: "empty", publish_busy?: false)}

        {:error, :forbidden_password} ->
          {:noreply, assign(socket, publish_sheet: "blocked", publish_busy?: false)}

        {:error, :rate_limited} ->
          {:noreply,
           assign(socket,
             publish_notice: "Çok sık yayın. Biraz bekle.",
             publish_busy?: false
           )}

        {:error, _} ->
          {:noreply,
           assign(socket,
             publish_notice: "Yayınlanamadı. Bağlantıyı kontrol et.",
             publish_busy?: false
           )}
      end
    end
  end

  defp broadcast_note(socket) do
    note = socket.assigns[:note]

    if note do
      Phoenix.PubSub.broadcast_from(
        EAnyPanel.PubSub,
        self(),
        "notingen:notes:#{socket.assigns.current_user.id}",
        {:note_changed, note.id, note.rev || 1, self()}
      )
    end

    socket
  end

  defp load_notes(socket) do
    notes =
      Hub.list_cards(socket.assigns.current_user.id, "note", socket.assigns.query, "")
      |> Enum.reject(&EAnyPanel.SkillPath.home_hidden_note?/1)
      |> filter_publish(socket)

    limit = socket.assigns[:notes_limit] || 40

    socket
    |> assign(:notes, Enum.take(notes, limit))
    |> assign(:notes_more?, length(notes) > limit)
    |> assign(:blog_marks, Blog.marks_for_user(socket.assigns.current_user.id))
  end

  defp filter_publish(notes, socket) do
    marks = Blog.marks_for_user(socket.assigns.current_user.id)

    case socket.assigns[:publish_filter] do
      "live" -> Enum.filter(notes, &Map.has_key?(marks, &1.id))
      "draft" -> Enum.reject(notes, &Map.has_key?(marks, &1.id))
      _ -> notes
    end
  end

  defp load_view(socket) do
    view = Content.normalize_view(socket.assigns[:view] || "all")

    blocks =
      if view in ["all", "domains"] do
        []
      else
        Content.list_view(socket.assigns.current_user.id, view)
        |> Enum.map(&enrich_block/1)
      end

    socket
    |> assign(view: view, view_blocks: blocks, page_title: view_title(view))
    |> maybe_load_domains()
  end

  defp maybe_load_domains(socket) do
    if socket.assigns.view == "domains" do
      user_id = socket.assigns.current_user.id
      _ = Domains.sync_reminders(user_id)

      assign(socket,
        domains:
          Domains.list(user_id,
            q: socket.assigns.query,
            filter: socket.assigns.domain_filter || "all"
          ),
        domain_accounts: Domains.list_accounts(user_id),
        domain_passwords: PersonalPasswords.list(user_id),
        domain_hosts: Infra.list_hosts(user_id)
      )
    else
      socket
    end
  end

  defp maybe_load_domain_refs(socket) do
    if socket.assigns[:domain] do
      user_id = socket.assigns.current_user.id

      assign(socket,
        domain_accounts: Domains.list_accounts(user_id),
        domain_passwords: PersonalPasswords.list(user_id),
        domain_hosts: Infra.list_hosts(user_id)
      )
    else
      socket
    end
  end

  defp reload_domain(socket) do
    user_id = socket.assigns.current_user.id
    domain = Domains.get!(user_id, socket.assigns.domain.id)
    assign(socket, domain: domain)
  end

  defp home_nav_current(_view, _note), do: "notingen"

  defp load_inbox(socket) do
    assign(socket, inbox: Inbox.summary(socket.assigns.current_user.id))
  end

  defp pending_deploy_count(user) do
    if EAnyPanel.Accounts.admin?(user) do
      EAnyPanel.DeployGate.pending_count()
    else
      0
    end
  end

  defp maybe_capture_share(socket, params) do
    url = share_url(params)

    cond do
      is_nil(url) ->
        socket

      socket.assigns[:share_captured?] ->
        socket

      true ->
        title = blank_str(params["title"]) || url

        case Content.add_link_block(socket.assigns.current_user.id, %{
               "url" => url,
               "title" => title
             }) do
          {:ok, _} ->
            _ = maybe_pin_akis(socket.assigns.current_user.id, url, title)

            if EAnyPanel.Capabilities.enabled?(socket.assigns.current_user.id, "sources") do
              _ = EAnyPanel.Sources.import_link(socket.assigns.current_user, url, title)

              socket
              |> assign(share_captured?: true, draft_url: "", draft_title: "")
              |> put_flash(:info, "Gizli olarak geldi.")
              |> push_navigate(to: ~p"/admin/notingen/kaynaklar")
            else
              socket
              |> assign(share_captured?: true, draft_url: "", draft_title: "")
              |> put_flash(:info, "Bağlantı yakalandı")
              |> push_patch(to: ~p"/admin/notingen?view=links")
            end

          {:error, _} ->
            assign(socket, draft_url: url, draft_title: title)
        end
    end
  end

  defp maybe_pin_akis(user_id, url, title) do
    if EAnyPanel.Akis.enabled?(user_id) do
      EAnyPanel.Akis.pin_url(user_id, url, title: title, source: "share")
    else
      :ok
    end
  end

  defp share_url(params) do
    blank_str(params["url"]) || url_from_text(params["text"])
  end

  defp url_from_text(text) when is_binary(text) do
    trimmed = String.trim(text)
    if String.match?(trimmed, ~r/^https?:\/\/\S+$/i), do: trimmed, else: nil
  end

  defp url_from_text(_), do: nil

  defp blank_str(nil), do: nil
  defp blank_str(""), do: nil
  defp blank_str(value) when is_binary(value), do: String.trim(value)
  defp blank_str(_), do: nil

  defp password_block_attrs(_user_id, nil), do: nil

  defp password_block_attrs(user_id, note_id) do
    Content.list_blocks(user_id, note_id)
    |> Enum.find(&(&1.type == "password"))
    |> case do
      nil -> nil
      block -> block.attrs || %{}
    end
  end

  defp enrich_block(%{type: "link"} = block) do
    attrs = block.attrs || %{}
    url = Map.get(attrs, "url") || ""
    title = Map.get(attrs, "title") || ""

    if Map.get(attrs, "domain") in [nil, ""] and url != "" do
      preview = LinkPreview.card(url)
      title = if(title == "", do: preview[:title] || url, else: title)

      %{
        block
        | attrs:
            Map.merge(attrs, %{
              "domain" => preview[:domain],
              "image_url" => preview[:image_url] || Map.get(attrs, "image_url"),
              "favicon_url" => preview[:favicon_url],
              "description" => preview[:description] || Map.get(attrs, "description"),
              "accent" => LinkPreview.accent_for_card(title, preview[:domain], url),
              "initial" => LinkPreview.initial_for_card(title, preview[:domain], url),
              "title" => title
            })
      }
    else
      domain = Map.get(attrs, "domain")
      title = if(title == "", do: domain || url, else: title)

      %{
        block
        | attrs:
            Map.merge(attrs, %{
              "accent" => LinkPreview.accent_for_card(title, domain, url),
              "initial" => LinkPreview.initial_for_card(title, domain, url),
              "title" => title
            })
      }
    end
  end

  defp enrich_block(block), do: block

  defp note_cover_color(note) do
    seed = to_string(note.id) <> (note.title || "")
    LinkPreview.accent_color(seed)
  end

  defp note_snippet(note) do
    note.body
    |> to_string()
    |> EAnyPanel.Blog.Html.drop_repeated_title(note.title)
    |> EAnyPanel.Blog.Html.public_markdown()
    |> EAnyPanel.Blog.Html.strip_drawing_tokens()
    |> String.replace(~r/!\[[^\]]*\]\([^)]+\)/, "")
    |> String.replace(~r/https?:\/\/\S+/i, "")
    |> String.replace(~r/[#>*`\[\]]/, "")
    |> String.replace(~r/\s+/, " ")
    |> String.trim()
    |> String.slice(0, 120)
  end

  defp tag_list(nil), do: []
  defp tag_list(""), do: []

  defp tag_list(tags) when is_binary(tags) do
    tags
    |> String.split([",", " "], trim: true)
    |> Enum.reject(&(&1 == ""))
    |> Enum.take(6)
  end

  defp tag_list(_), do: []


  defp keep_or_clean_title(incoming, stored) do
    stored = stored |> to_string()
    cleaned_stored = EAnyPanel.Blog.Html.clean_public_title(stored)
    incoming = incoming |> to_string()

    if String.trim(incoming) == cleaned_stored and stored != cleaned_stored do
      stored
    else
      EAnyPanel.Blog.Html.clean_public_title(incoming)
    end
  end

  defp note_title(title, body) do
    title = title |> to_string() |> String.trim()

    if title == "" or title in ["Yeni not", "Untitled", untitled_title()] do
      body
      |> to_string()
      |> String.split("\n", parts: 2)
      |> hd()
      |> String.trim()
      |> String.replace(~r/^#+\s*/, "")
      |> EAnyPanel.Blog.Html.clean_public_title()
      |> String.slice(0, 80)
      |> case do
        "" -> untitled_title()
        value -> value
      end
    else
      title
    end
  end

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current={home_nav_current(@view, @note)}
      title={if(@note, do: @note.title || gettext("Note"), else: @page_title)}
      show_fab={is_nil(@note)}
      fab_event="new"
      fab_label={gettext("New note")}
      compact_header={not is_nil(@note)}
    >
      <:actions>
        <%= if @note do %>
          <button
            id="back-notes"
            type="button"
            class="ntg-icon-btn"
            phx-click="back"
            aria-label={gettext("Back to list")}
          >
            <.icon name="hero-chevron-left" class="size-5" />
          </button>
          <button
            :if={@blog_post && Blog.stale?(@blog_post, @note)}
            id="note-publish-status"
            type="button"
            class="ntg-chip-btn"
            phx-click="open_publish_sheet"
          >
            Yayında · değişiklik var
          </button>
          <button
            :if={@blog_post && !Blog.stale?(@blog_post, @note)}
            id="note-publish-status"
            type="button"
            class="ntg-chip-btn"
            phx-click="open_publish_sheet"
          >
            Yayında
          </button>
          <button
            :if={is_nil(@blog_post)}
            id="note-publish-status"
            type="button"
            class="ntg-chip-btn"
            phx-click="open_publish_sheet"
          >
            Taslak
          </button>
          <button
            :if={is_nil(@blog_post)}
            id="note-publish-main"
            type="button"
            class="btn btn-primary btn-sm min-h-11"
            phx-click="open_publish_sheet"
          >
            Yayınla
          </button>
          <button
            :if={@blog_post && Blog.stale?(@blog_post, @note)}
            id="note-publish-main"
            type="button"
            class="btn btn-primary btn-sm min-h-11"
            phx-click="update_blog"
            phx-disable-with="Güncelleniyor"
          >
            Güncelle
          </button>
          <button
            id="open-share-sheet"
            type="button"
            class="ntg-chip-btn"
            phx-click="open_share_sheet"
          >
            <.icon name="hero-paper-airplane" class="size-4" />
            <span class="hidden sm:inline">{gettext("Send")}</span>
          </button>
          <div class="relative">
            <button
              id={"note-menu-btn-#{@note.id}"}
              type="button"
              class="ntg-icon-btn"
              phx-click="toggle_note_menu"
              phx-value-id={@note.id}
              aria-label={gettext("More")}
            >
              <.icon name="hero-ellipsis-horizontal" class="size-5" />
            </button>
            <div
              :if={@note_menu_open?}
              id={"note-menu-#{@note.id}"}
              class="ntg-menu"
              phx-click-away="close_note_menu"
            >
              <button
                id={"pin-note-#{@note.id}"}
                type="button"
                class="ntg-menu-item"
                phx-click="toggle_pin"
                phx-value-id={@note.id}
              >
                {if @note.pinned, do: gettext("Unpin"), else: gettext("Pin")}
              </button>
              <button
                id="note-md-mirror-open"
                type="button"
                class="ntg-menu-item"
                phx-click="open_md_mirror"
              >
                MD kopyası
              </button>
              <button
                id={"delete-note-#{@note.id}"}
                type="button"
                class="ntg-menu-item text-error"
                phx-click="ask_delete_note"
              >
                Sil
              </button>
            </div>
          </div>
        <% else %>
          <button
            id="toggle-import"
            type="button"
            class="ntg-icon-btn"
            phx-click="toggle_import"
            aria-label={gettext("Import")}
          >
            <.icon name="hero-arrow-up-tray" class="size-5" />
          </button>
        <% end %>
      </:actions>

      <%= if @note do %>
        <section
          id="note-editor-page"
          class="ntg-editor min-w-0 overflow-x-hidden"
          phx-hook="MdMirror"
        >
          <p
            :if={@note.md_mirror}
            id="note-md-mirror-status"
            class="mb-2 text-xs opacity-70"
          >
            MD kopyası açık · {MdMirror.folder_label(@note.md_folder)} · sunucu
          </p>
          <.form
            for={to_form(%{"title" => @note.title, "tags" => @note.tags || ""}, as: :note)}
            id={"note-meta-form-#{@note.id}"}
            phx-hook="NoteMeta"
            phx-update="ignore"
            phx-submit="update_meta"
            class="min-w-0"
          >
            <input
              id="note-title-input"
              name="note[title]"
              value={EAnyPanel.Blog.Html.clean_public_title(@note.title)}
              data-note-title
              class="ntg-title-input"
              placeholder={gettext("Untitled")}
              autocomplete="off"
            />
            <div class="mt-2 hidden min-w-0 flex-wrap items-center gap-2" id="note-tags-row">
              <span
                :for={tag <- tag_list(@note.tags)}
                class="ntg-tag-chip"
              >
                {tag}
              </span>
              <input
                id="note-tags-input"
                name="note[tags]"
                value={@note.tags || ""}
                data-note-tags
                class="ntg-tags-input"
                placeholder={gettext("Add tag")}
                autocomplete="off"
              />
            </div>
          </.form>

          <div class="mt-2 flex min-w-0 flex-wrap items-center gap-2">
            <span
              id="editor-status"
              data-editor-status
              data-state={@editor_status}
              data-saving-label="Kaydediliyor"
              data-saved-label="Kaydedildi"
              data-failed-label="Kaydedilemedi, bu cihazda duruyor"
              data-pending-label="Kaydedilemedi, bu cihazda duruyor"
              data-conflict-label="Bu not başka yerde değişti"
              data-draft-label="Kaydedilemedi, bu cihazda duruyor"
              class="ntg-status-bar"
              aria-live="polite"
            >
              <span class="ntg-save-dot" data-state={@editor_status}></span>
              <span class="ntg-status-text">
                <%= case @editor_status do %>
                  <% "saving" -> %>
                    Kaydediliyor
                  <% "saved" -> %>
                    Kaydedildi
                  <% "error" -> %>
                    Kaydedilemedi, bu cihazda duruyor
                  <% "pending" -> %>
                    Kaydedilemedi, bu cihazda duruyor
                  <% "conflict" -> %>
                    Bu not başka yerde değişti
                  <% "draft" -> %>
                    Kaydedilemedi, bu cihazda duruyor
                  <% _ -> %>
                <% end %>
              </span>
            </span>
          </div>

          <div
            :if={@editor_status in ["error", "pending", "conflict"]}
            id="note-save-banner"
            class="ntg-save-banner mt-2"
            role="status"
          >
            <%= cond do %>
              <% @editor_status == "error" -> %>
                <p>{gettext("Save failed. Your draft is kept on this device.")}</p>
                <button
                  id="note-save-retry"
                  type="button"
                  class="ntg-chip-btn"
                >
                  {gettext("Retry save")}
                </button>
              <% @editor_status == "pending" -> %>
                <p>{gettext("Save pending. Reconnect to finish saving.")}</p>
              <% @editor_status == "conflict" -> %>
                <p>{gettext("This note changed elsewhere. Choose which copy to keep.")}</p>
            <% end %>
          </div>

          <div
            :if={@save_conflict}
            id="note-save-conflict"
            class="ntg-save-conflict mt-2"
          >
            <p class="text-sm font-medium">{gettext("Save conflict")}</p>
            <p class="mt-1 text-xs opacity-70">
              {gettext("The server copy and this device copy are both kept until you choose.")}
            </p>
            <div class="mt-2 flex flex-wrap gap-2">
              <button
                id="note-conflict-keep-local"
                type="button"
                class="ntg-chip-btn"
              >
                {gettext("Keep this device copy")}
              </button>
              <button
                id="note-conflict-use-server"
                type="button"
                class="ntg-chip-btn"
                phx-click="resolve_note_conflict"
                phx-value-choice="server"
              >
                {gettext("Use server copy")}
              </button>
            </div>
          </div>

          <EAnyPanelWeb.CaseTrack.panel
            :if={@case_track?}
            note={@note}
            revisions={@note_revisions}
          />

          <section id="note-share-box" class="sr-only" aria-hidden="true">
            <span id="note-visibility">{visibility_label(@note.visibility)}</span>
          </section>

          <EAnyPanelWeb.DomainNote.summary :if={@domain} domain={@domain} />

          <div class="note-editor-wrap relative mt-4 min-w-0" id="note-editor-shell">
            <div
              id="note-editor-modes"
              data-editor-modes
              class="note-editor-modes hidden"
              role="tablist"
              aria-label={gettext("Editor view")}
            >
              <button
                id="editor-mode-visual"
                type="button"
                role="tab"
                data-mode="visual"
                class="mode-btn is-active"
                aria-selected="true"
              >
                {gettext("Write")}
              </button>
              <button
                id="editor-mode-source"
                type="button"
                role="tab"
                data-mode="source"
                class="mode-btn"
                aria-selected="false"
              >
                {gettext("Source")}
              </button>
            </div>
            <div id="note-editor-chrome" class="note-editor-chrome" phx-update="ignore">
              <button
                id="note-editor-plus"
                type="button"
                class="toolbar-btn"
                data-editor-plus
                aria-label="Ekle"
              >
                +
              </button>
              <button
                id="note-editor-attach"
                type="button"
                class="toolbar-btn"
                data-editor-attach
                aria-label="Fotoğraf veya dosya ekle"
              >
                Fotoğraf
              </button>
              <button
                id="note-editor-preview"
                type="button"
                class="toolbar-btn"
                data-mode="preview"
                aria-label="Önizleme"
              >
                Önizle
              </button>
              <button
                id="note-editor-up"
                type="button"
                class="toolbar-btn"
                data-move="up"
                hidden
                aria-label="Yukarı taşı"
              >
                Yukarı
              </button>
              <button
                id="note-editor-down"
                type="button"
                class="toolbar-btn"
                data-move="down"
                hidden
                aria-label="Aşağı taşı"
              >
                Aşağı
              </button>
              <input
                id="note-editor-file"
                type="file"
                accept="image/jpeg,image/png,image/webp,video/mp4,video/quicktime,video/webm"
                multiple
                hidden
              />
              <span id="note-editor-upload" class="text-xs opacity-70" hidden></span>
            </div>
            <div
              id="note-editor-toolbar"
              data-editor-toolbar
              class="note-editor-toolbar is-quiet"
              hidden
              role="toolbar"
              aria-label={gettext("Formatting")}
            >
              <button
                type="button"
                class="toolbar-btn"
                data-cmd="h1"
                aria-label={gettext("Heading 1")}
              >
                H1
              </button>
              <button
                type="button"
                class="toolbar-btn"
                data-cmd="h2"
                aria-label={gettext("Heading 2")}
              >
                H2
              </button>
              <button type="button" class="toolbar-btn" data-cmd="bold" aria-label={gettext("Bold")}>
                B
              </button>
              <button
                type="button"
                class="toolbar-btn"
                data-cmd="italic"
                aria-label={gettext("Italic")}
              >
                I
              </button>
              <button
                type="button"
                class="toolbar-btn"
                data-cmd="todo"
                aria-label={gettext("Checklist")}
              >
                {gettext("Todo")}
              </button>
              <button type="button" class="toolbar-btn" data-cmd="bullet" aria-label={gettext("List")}>
                {gettext("List")}
              </button>
              <button type="button" class="toolbar-btn" data-cmd="link" aria-label={gettext("Link")}>
                {gettext("Link")}
              </button>
              <button
                type="button"
                class="toolbar-btn"
                data-cmd="slash"
                aria-label={gettext("Commands")}
              >
                /
              </button>
            </div>
            <div
              id={"note-editor-#{@note.id}"}
              phx-hook="NoteEditor"
              phx-update="ignore"
              data-note-id={@note.id}
              data-markdown={@note.body || ""}
              data-rev={@note.rev || 1}
              data-title={@note.title}
              data-placeholder={gettext("Start writing. Type / for commands.")}
              data-aria-label={gettext("Note body")}
              class="note-editor-host"
            >
            </div>
            <textarea
              id={"note-editor-source-#{@note.id}"}
              data-editor-source
              class="note-editor-source"
              hidden
              spellcheck="false"
              autocomplete="off"
              autocapitalize="off"
              aria-label={gettext("Markdown source")}
              placeholder={gettext("# Title\n\nWrite Markdown…")}
            ></textarea>
            <div id="slash-menu" data-slash-menu hidden class="slash-menu" phx-update="ignore"></div>
            <div
              id="note-editor-preview-pane"
              data-editor-preview
              class="note-editor-preview blog-prose"
              hidden
            >
            </div>
          </div>

          <div
            :if={@delete_confirm?}
            id="note-delete-confirm"
            class="ntg-sheet-backdrop"
            phx-click="cancel_delete_note"
          >
            <div class="ntg-sheet" role="dialog" aria-label="Notu sil">
              <p class="text-sm font-semibold">Bu not silinsin mi?</p>
              <p :if={@blog_post} class="mt-2 text-sm">Yayındaki yazı da kalkar.</p>
              <div class="mt-3 flex gap-2">
                <button
                  id="note-delete-yes"
                  type="button"
                  class="btn btn-error min-h-11"
                  phx-click="delete_note"
                  phx-value-id={@note.id}
                >
                  Sil
                </button>
                <button type="button" class="btn btn-ghost min-h-11" phx-click="cancel_delete_note">
                  Vazgeç
                </button>
              </div>
            </div>
          </div>

          <div
            :if={@publish_undo}
            id="publish-undo-bar"
            class="publish-undo-bar"
            role="status"
          >
            <p>Yayından kaldırıldı. Notun duruyor.</p>
            <button
              id="publish-undo"
              type="button"
              class="btn btn-primary min-h-11"
              phx-click="undo_unpublish"
            >
              Geri al
            </button>
          </div>

          <div
            :if={@publish_sheet}
            id="publish-sheet"
            class="ntg-sheet-backdrop"
            phx-click="close_publish_sheet"
            phx-window-keydown="close_publish_sheet"
            phx-key="Escape"
          >
            <div
              id="publish-sheet-panel"
              class="ntg-sheet"
              role="dialog"
              aria-label="Yayın"
              phx-click-away="close_publish_sheet"
            >
              <div class="mb-2 flex items-center justify-between">
                <div class="mx-auto h-1 w-10 rounded-full bg-base-300"></div>
                <button
                  id="publish-close"
                  type="button"
                  class="ntg-icon-btn min-h-11 min-w-11"
                  phx-click="close_publish_sheet"
                  aria-label="Kapat"
                >
                  Kapat
                </button>
              </div>
              <p :if={@publish_notice} id="publish-notice" class="mb-2 text-sm">{@publish_notice}</p>

              <%= cond do %>
                <% @publish_sheet == "empty" -> %>
                  <p id="publish-empty" class="text-sm">
                    Boş not yayınlanamaz. Önce bir şey yaz veya fotoğraf ekle.
                  </p>
                <% @publish_sheet == "blocked" -> %>
                  <p id="publish-blocked" class="text-sm">Şifre bloğu olan not yayınlanamaz.</p>
                <% @publish_sheet == "address" -> %>
                  <p class="text-sm font-semibold">Blog adresi seç</p>
                  <form
                    id="publish-handle-form"
                    phx-submit="claim_blog_handle"
                    class="mt-3 grid gap-2"
                  >
                    <input
                      id="publish-handle"
                      name="handle"
                      class="input input-bordered min-h-11"
                      placeholder="ornek"
                      autocomplete="off"
                    />
                    <button id="publish-handle-save" type="submit" class="btn btn-primary min-h-11">
                      Adresi kaydet
                    </button>
                  </form>
                <% @publish_sheet in ["success", "live", "stale", "updated"] -> %>
                  <p id="publish-live-title" class="text-sm font-semibold">
                    {if @publish_sheet == "updated", do: "Güncellendi", else: "Yayında"}
                  </p>
                  <div class="mt-3 grid gap-2">
                    <button
                      id="publish-share"
                      type="button"
                      class="btn btn-primary min-h-11"
                      data-share={
                        @blog_site && @blog_post && Blog.canonical_post(@blog_site, @blog_post)
                      }
                    >
                      Paylaş
                    </button>
                    <button
                      id="publish-copy"
                      type="button"
                      class="btn btn-outline min-h-11"
                      data-copy={
                        @blog_site && @blog_post && Blog.canonical_post(@blog_site, @blog_post)
                      }
                    >
                      Bağlantıyı kopyala
                    </button>
                    <a
                      :if={@blog_site && @blog_post}
                      id="publish-view"
                      class="btn btn-outline min-h-11"
                      href={Blog.canonical_post(@blog_site, @blog_post)}
                      target="_blank"
                      rel="noopener"
                    >
                      Yazıyı gör
                    </a>
                    <a
                      :if={@publish_sheet == "stale" && @blog_site && @blog_post}
                      id="publish-view-live"
                      class="btn btn-ghost min-h-11"
                      href={Blog.canonical_post(@blog_site, @blog_post)}
                      target="_blank"
                      rel="noopener"
                    >
                      Yayındaki hali gör
                    </a>
                    <button
                      :if={@publish_sheet == "stale"}
                      id="publish-revert"
                      type="button"
                      class="btn btn-ghost min-h-11"
                      phx-click="revert_published"
                    >
                      Değişiklikleri geri al
                    </button>
                    <button
                      :if={@revert_undo}
                      id="publish-undo-revert"
                      type="button"
                      class="btn btn-ghost min-h-11"
                      phx-click="undo_revert"
                    >
                      Geri al
                    </button>
                    <button
                      id="publish-unpublish"
                      type="button"
                      class="btn btn-ghost min-h-11"
                      phx-click="unpublish_blog"
                    >
                      Yayından kaldır
                    </button>
                  </div>
                <% true -> %>
                  <p class="text-sm font-semibold">Yayınla</p>
                  <div id="publish-preview" class="mt-3 rounded-2xl border border-base-300 p-3">
                    <p class="text-sm font-semibold">{@publish_preview && @publish_preview.title}</p>
                    <p class="mt-1 text-xs opacity-70">
                      {@publish_preview && @publish_preview.excerpt}
                    </p>
                  </div>
                  <p class="mt-2 text-sm">Herkes görebilir</p>
                  <p :if={@blog_site} id="publish-address" class="text-xs opacity-70">
                    /{@blog_site.handle}
                  </p>
                  <form id="publish-confirm-form" phx-submit="publish_blog" class="mt-3 grid gap-2">
                    <input
                      id="publish-title"
                      name="title"
                      value={@publish_preview && @publish_preview.title}
                      class="input input-bordered min-h-11"
                      aria-label="Başlık"
                    />
                    <button
                      id="publish-confirm"
                      type="submit"
                      class="btn btn-primary min-h-11"
                      phx-disable-with="Yayınlanıyor"
                    >
                      Yayınla
                    </button>
                  </form>
              <% end %>
            </div>
          </div>

          <EAnyPanelWeb.DomainNote.card
            :if={@domain}
            domain={@domain}
            hosts={@domain_hosts}
            passwords={@domain_passwords}
            accounts={@domain_accounts}
          />

          <EAnyPanelWeb.CapabilityNote.panel
            note={@note}
            caps={@caps}
            guest_share_url={@guest_share_url}
            blocks={@note_blocks}
          />

          <div
            :if={@link_cards != []}
            id="note-link-cards"
            class="ntg-masonry mt-4"
          >
            <a
              :for={card <- @link_cards}
              id={"note-link-card-#{:erlang.phash2(card.url)}"}
              href={card.url}
              target="_blank"
              rel="noopener noreferrer"
              class="ntg-pin-card ntg-link-card"
            >
              <div
                class="ntg-pin-cover"
                style={"background: #{card.accent}"}
              >
                <img
                  :if={card.image_url}
                  src={card.image_url}
                  alt=""
                  loading="lazy"
                  class="ntg-pin-img"
                />
                <span :if={!card.image_url} class="ntg-pin-initial">{card.initial}</span>
              </div>
              <div class="ntg-pin-body">
                <div class="flex items-center gap-2">
                  <img
                    :if={card.favicon_url}
                    src={card.favicon_url}
                    alt=""
                    class="size-4 rounded"
                    loading="lazy"
                  />
                  <p class="truncate text-xs opacity-60">{card.domain}</p>
                </div>
                <p class="mt-1 line-clamp-2 text-sm font-semibold leading-snug">{card.title}</p>
              </div>
            </a>
          </div>
        </section>

        <div
          :if={@share_sheet_open?}
          id="share-sheet"
          class="ntg-sheet-backdrop"
          phx-click="close_share_sheet"
        >
          <div
            class="ntg-sheet"
            id="share-sheet-panel"
            role="dialog"
            aria-label="Gönder"
            phx-click-away="close_share_sheet"
          >
            <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
            <p class="text-sm font-semibold">Gönder</p>
            <p class="mt-1 text-xs opacity-60">
              Mesaj, onaylı şifre veya yayın. Şifre not metninde gitmez.
            </p>
            <div id="note-send-actions" class="mt-4 grid gap-3">
              <div id="send-note-message" class="grid gap-2 rounded-2xl border border-base-300 p-3">
                <p class="text-sm font-medium">Mesaja gönder</p>
                <form id="peer-search-form" phx-change="peer_search" class="min-w-0">
                  <input
                    id="peer-search-input"
                    type="search"
                    name="q"
                    value={@peer_query}
                    phx-debounce="200"
                    class="input input-bordered min-h-11 w-full"
                    placeholder="Alıcı e-posta ara"
                    aria-label="Alıcı ara"
                  />
                </form>
                <div :if={@send_peers == []} id="send-peers-empty" class="text-xs opacity-60">
                  Alıcı yok. Önce birine yazmış olmanız veya e-posta aramanız gerekir.
                </div>
                <div id="send-peers" class="grid max-h-40 gap-1 overflow-y-auto">
                  <button
                    :for={peer <- @send_peers}
                    id={"send-peer-#{peer.id}"}
                    type="button"
                    class="btn btn-primary btn-sm min-h-11 justify-start"
                    phx-click="send_note_message"
                    phx-value-peer_id={peer.id}
                  >
                    {peer.email}
                  </button>
                </div>
              </div>
              <button
                id="send-password-approval"
                type="button"
                class="btn btn-outline btn-block min-h-11 justify-start"
                phx-click="send_password_approval"
              >
                Şifre gönder
              </button>
            </div>
            <div :if={@note_has_password?} id="password-unshareable" class="mt-3 text-sm opacity-80">
              Şifre bloğu var — yayın kapalı; şifre yalnızca onayla gider.
            </div>
            <p class="mt-4 text-xs font-semibold uppercase tracking-wide opacity-50">Bağlantı</p>
            <div :if={!@note_has_password?} id="share-segments" class="ntg-segments mt-2">
              <button
                type="button"
                id="share-private"
                class={["ntg-segment", (@note.visibility || "private") == "private" && "is-active"]}
                phx-click="unshare"
              >
                Özel
              </button>
              <button
                type="button"
                id="share-followers"
                class={["ntg-segment", @note.visibility == "followers" && "is-active"]}
                phx-click="ask_share"
                phx-value-visibility="followers"
              >
                Takipçilere aç
              </button>
              <button
                type="button"
                id="share-public"
                class={["ntg-segment", @note.visibility == "public" && "is-active"]}
                phx-click="ask_share"
                phx-value-visibility="public"
              >
                Bağlantıyla paylaş
              </button>
            </div>
            <p
              :if={@note.visibility == "public" and @note.public_slug}
              id="note-public-url"
              class="mt-3 break-all text-xs"
            >
              <a class="link" href={~p"/p/#{@note.public_slug}"} target="_blank">
                /p/{@note.public_slug}
              </a>
            </p>
            <div
              :if={@share_confirm}
              id="share-confirm"
              class="mt-3 rounded-2xl border border-warning/40 bg-warning/10 p-3"
            >
              <p class="text-sm">
                Bu notu şununla paylaşmak üzeresiniz: <strong>{@share_confirm.audience}</strong>
              </p>
              <div class="mt-2 flex gap-2">
                <button
                  id="confirm-share"
                  type="button"
                  class="btn btn-sm btn-primary min-h-11"
                  phx-click="confirm_share"
                >
                  Onayla
                </button>
                <button
                  id="cancel-share"
                  type="button"
                  class="btn btn-sm btn-ghost min-h-11"
                  phx-click="cancel_share"
                >
                  Vazgeç
                </button>
              </div>
            </div>
            <button
              :if={@note.visibility != "private"}
              id="unshare-note"
              type="button"
              class="btn btn-ghost btn-sm mt-3 min-h-11 w-full"
              phx-click="unshare"
            >
              Paylaşımı kapat
            </button>
          </div>
        </div>
      <% else %>
        <section
          id="notes-home"
          class="grid min-w-0 gap-3 overflow-x-hidden"
          phx-hook="PasteCapture"
        >
          <.link
            :if={@pending_deploy_count > 0}
            id="deploy-pending-pill"
            navigate={~p"/admin/notingen/deploy"}
            class="ntg-chip-btn w-full justify-between"
          >
            <span>Canlıya alma · {@pending_deploy_count} bekliyor</span>
            <.icon name="hero-chevron-right" class="size-4 opacity-70" />
          </.link>

          <.link
            :if={@inbox.badge > 0}
            id="inbox-strip"
            navigate={~p"/admin/notingen/gelen"}
            class="ntg-chip-btn w-full justify-between"
          >
            <span>
              {gettext("Inbox")} · {@inbox.unread_messages} {gettext("messages")} · {@inbox.pending_approvals} {gettext(
                "approvals"
              )}
            </span>
            <.icon name="hero-chevron-right" class="size-4 opacity-70" />
          </.link>

          <.link
            :if={@futbol_reminder}
            id="futbol-reminder-strip"
            navigate={~p"/admin/notingen/gelisim"}
            class="ntg-chip-btn w-full justify-between"
          >
            <span>
              {@futbol_reminder[:pack_label] || "Futbol"} · {@futbol_reminder.title} — bugün kolay adımla 3 dakika tekrar deneyelim
            </span>
            <.icon name="hero-chevron-right" class="size-4 opacity-70" />
          </.link>

          <div id="notes-capture-row" class="grid gap-2">
            <form id="quick-capture" phx-submit="quick_capture" class="ntg-quick-capture">
              <input
                id="quick-note-input"
                type="text"
                name="body"
                class="ntg-quick-capture-input"
                placeholder={gettext("Quick note")}
                aria-label={gettext("Quick note")}
                autocomplete="off"
                enterkeyhint="done"
              />
              <button id="quick-note-save" type="submit" class="ntg-chip-btn shrink-0">
                {gettext("Save")}
              </button>
              <div class="hidden md:block">
                <button
                  id="desktop-new-note"
                  type="button"
                  class="ntg-chip-btn shrink-0"
                  phx-click="new"
                >
                  {gettext("New note")}
                </button>
              </div>
            </form>

            <div class="flex min-w-0 items-center gap-2 overflow-x-auto">
              <form id="note-search" phx-change="search" class="ntg-search min-w-0 flex-1">
                <input
                  type="search"
                  name="q"
                  value={@query}
                  phx-debounce="250"
                  class="ntg-search-input"
                  placeholder={gettext("Search notes · paste a URL")}
                  aria-label={gettext("Search notes")}
                />
              </form>
            </div>
          </div>

          <div :if={@view == "all" && @blog_site} id="publish-filters" class="flex gap-2">
            <button
              id="filter-all"
              type="button"
              class="ntg-chip-btn"
              phx-click="set_publish_filter"
              phx-value-filter="all"
            >
              Tümü
            </button>
            <button
              id="filter-draft"
              type="button"
              class="ntg-chip-btn"
              phx-click="set_publish_filter"
              phx-value-filter="draft"
            >
              Taslaklar
            </button>
            <button
              id="filter-live"
              type="button"
              class="ntg-chip-btn"
              phx-click="set_publish_filter"
              phx-value-filter="live"
            >
              Yayında
            </button>
          </div>

          <div
            :if={@view == "all"}
            id="simple-notes"
            class={[@notes != [] && "ntg-masonry"]}
          >
            <div
              :if={@notes == []}
              id="simple-notes-empty"
              class="flex flex-col items-center gap-2 py-10 text-center text-sm opacity-80"
            >
              <.chip id="notes-empty-slogan" name="empty-note" />
              <p class="opacity-70">{gettext("No notes yet. Tap + to start writing.")}</p>
            </div>
            <article
              :for={note <- @notes}
              id={"simple-note-#{note.id}"}
              class="ntg-pin-card group"
              phx-hook="LongPress"
              data-id={note.id}
              data-long-press-event="open_note_actions"
            >
              <button
                type="button"
                id={"open-note-#{note.id}"}
                class="w-full text-left"
                phx-click="open"
                phx-value-id={note.id}
              >
                <div class="ntg-pin-cover" style={"background: #{note_cover_color(note)}"}>
                  <span :if={note.pinned} class="ntg-pin-badge">{gettext("Pinned")}</span>
                  <span class="ntg-pin-initial">{String.first(EAnyPanel.Blog.Html.clean_public_title(note.title) || "?") || "?"}</span>
                </div>
                <div class="ntg-pin-body">
                  <p class="line-clamp-2 text-sm font-semibold leading-snug">{EAnyPanel.Blog.Html.clean_public_title(note.title)}</p>
                  <p
                    :if={@blog_site && Map.has_key?(@blog_marks, note.id)}
                    class="mt-1 text-xs opacity-70"
                  >
                    {if Map.get(@blog_marks, note.id) != (note.rev || 1),
                      do: "Değişiklik var",
                      else: "Yayında"}
                  </p>
                  <p class="mt-1 line-clamp-3 text-xs opacity-70">
                    {note.snippet || note_snippet(note)}
                  </p>
                </div>
              </button>
            </article>
            <button
              :if={@notes_more?}
              id="notes-more"
              type="button"
              class="ntg-chip-btn"
              phx-click="notes_more"
            >
              Daha fazla
            </button>
          </div>

          <details id="notes-more" class="ntg-list-card">
            <summary class="min-h-11 cursor-pointer font-medium">Diğer not araçları</summary>
            <div
              id="notes-views"
              class="ntg-view-tabs"
              role="tablist"
              aria-label={gettext("Note views")}
            >
              <button
                :for={{key, _meta} <- Content.views()}
                id={"view-" <> key}
                type="button"
                role="tab"
                aria-selected={@view == key}
                class={["ntg-view-tab", @view == key && "is-active"]}
                phx-click="set_view"
                phx-value-view={key}
              >
                {view_title(key)}
              </button>
              <.link
                id="view-calendar"
                navigate={~p"/admin/notingen/takvim"}
                class="ntg-view-tab"
              >
                {gettext("Calendar")}
              </.link>
            </div>

            <div
              :if={@view == "all"}
              id="notes-templates"
              class="flex min-w-0 gap-2 overflow-x-auto pb-1"
            >
              <button
                :for={tpl <- @templates}
                id={"tpl-" <> tpl.slug}
                type="button"
                class="ntg-chip-btn shrink-0"
                phx-click="new_from_template"
                phx-value-slug={tpl.slug}
              >
                {template_title(tpl)}
              </button>
            </div>

            <EAnyPanelWeb.DomainNote.index
              :if={@view == "domains"}
              domains={@domains}
              filter={@domain_filter}
              query={@query}
              import_open?={@domain_import?}
              preview={@domain_preview}
              accounts={@domain_accounts}
              passwords={@domain_passwords}
            />

            <section :if={@view not in ["all", "domains"]} id="view-blocks" class="min-w-0">
              <form
                :if={@view == "reminders"}
                id="add-due-todo"
                phx-submit="add_due_todo"
                class="mb-3 flex gap-2"
              >
                <input
                  name="text"
                  class="input input-bordered min-h-11 min-w-0 flex-1"
                  placeholder={gettext("New reminder (today)")}
                  required
                />
                <button type="submit" class="btn btn-primary min-h-11">{gettext("Add")}</button>
              </form>
              <form
                :if={@view == "links"}
                id="add-link"
                phx-submit="add_link"
                class="mb-3 grid min-w-0 gap-2"
              >
                <input
                  name="url"
                  class="input input-bordered min-h-11 w-full"
                  placeholder="https://"
                  value={@draft_url}
                  required
                />
                <div class="flex gap-2">
                  <input
                    name="title"
                    class="input input-bordered min-h-11 min-w-0 flex-1"
                    placeholder={gettext("Title")}
                    value={@draft_title}
                  />
                  <button type="submit" class="btn btn-primary min-h-11">{gettext("Save")}</button>
                </div>
              </form>
              <div
                :if={@view == "passwords"}
                id="passwords-view-hint"
                class="mb-3 rounded-xl border border-base-300 bg-base-100 p-4"
              >
                <p class="text-sm opacity-80">
                  {gettext("Passwords are notes too. Add and open them in the vault.")}
                </p>
                <a href={~p"/admin/passwords"} class="btn btn-primary btn-sm mt-3" id="open-vault">
                  {gettext("Open vault")}
                </a>
              </div>

              <p :if={@view_blocks == []} class="py-10 text-center text-sm opacity-60">
                {gettext("Nothing in this view.")}
              </p>

              <div
                :if={@view == "links" and @view_blocks != []}
                id="links-masonry"
                class="ntg-masonry"
              >
                <article
                  :for={block <- @view_blocks}
                  id={"view-block-#{block.id}"}
                  class="ntg-pin-card ntg-link-card"
                >
                  <button
                    type="button"
                    class="w-full text-left"
                    phx-click="open"
                    phx-value-id={block.page_id}
                  >
                    <div
                      class="ntg-pin-cover"
                      style={"background: #{Map.get(block.attrs || %{}, "accent", "oklch(45% 0.14 262)")}"}
                    >
                      <img
                        :if={Map.get(block.attrs || %{}, "image_url")}
                        src={Map.get(block.attrs || %{}, "image_url")}
                        alt=""
                        class="ntg-pin-img"
                        loading="lazy"
                      />
                      <span :if={!Map.get(block.attrs || %{}, "image_url")} class="ntg-pin-initial">
                        {Map.get(block.attrs || %{}, "initial") || "L"}
                      </span>
                    </div>
                    <div class="ntg-pin-body">
                      <div class="flex items-center gap-2">
                        <img
                          :if={Map.get(block.attrs || %{}, "favicon_url")}
                          src={Map.get(block.attrs || %{}, "favicon_url")}
                          alt=""
                          class="size-4 rounded"
                          loading="lazy"
                        />
                        <p class="truncate text-xs opacity-60">
                          {Map.get(block.attrs || %{}, "domain") || Map.get(block.attrs || %{}, "url")}
                        </p>
                      </div>
                      <p class="mt-1 line-clamp-2 text-sm font-semibold">
                        {Map.get(block.attrs || %{}, "title") || Map.get(block.attrs || %{}, "url")}
                      </p>
                    </div>
                  </button>
                </article>
              </div>

              <div :if={@view != "links"} class="grid gap-2">
                <article
                  :for={block <- @view_blocks}
                  id={"view-block-#{block.id}"}
                  class="ntg-list-card"
                >
                  <div class="flex items-start gap-3">
                    <button
                      :if={block.type in ["todo", "checklist_item"]}
                      type="button"
                      id={"toggle-block-#{block.id}"}
                      phx-click="toggle_block"
                      phx-value-id={block.id}
                      aria-label={gettext("Toggle")}
                      class={[
                        "ntg-icon-btn ntg-check-btn",
                        block.checked && "is-checked"
                      ]}
                    >
                      {if block.checked, do: "✓", else: "○"}
                    </button>
                    <div class="min-w-0 flex-1">
                      <p class="font-medium">
                        {Map.get(block.attrs || %{}, "text") || Map.get(block.attrs || %{}, "title") ||
                          block.type}
                      </p>
                      <p class="text-xs opacity-60">
                        {(block.page && block.page.title) || gettext("Page")}
                        <%= if block.due_at do %>
                          · {LocalTime.format_day_time(block.due_at)}
                        <% end %>
                      </p>
                      <p :if={block.type == "price_watch"} class="text-xs">
                        {Map.get(block.attrs || %{}, "last_price") || "—"}
                        {Map.get(block.attrs || %{}, "currency")}
                      </p>
                    </div>
                    <button
                      type="button"
                      class="ntg-chip-btn"
                      phx-click="open"
                      phx-value-id={block.page_id}
                    >
                      {gettext("Open")}
                    </button>
                  </div>
                </article>
              </div>
            </section>

            <section
              :if={@view == "all"}
              id="device-vault-notes"
              phx-hook="DeviceVault"
              phx-update="ignore"
              data-kind="note"
              class="ntg-list-card border-warning/40"
            >
              <p class="font-semibold">{gettext("This device only")}</p>
              <p class="mt-1 text-xs opacity-70">
                {gettext("Encrypted in the browser. The server never receives plaintext.")}
              </p>
              <div data-vault-locked class="mt-3">
                <form
                  data-vault-unlock
                  id="device-vault-unlock"
                  class="grid gap-2 sm:grid-cols-[1fr_auto]"
                >
                  <input
                    class="input input-bordered w-full"
                    type="password"
                    name="passphrase"
                    placeholder={gettext("Device passphrase")}
                    required
                    autocomplete="off"
                  />
                  <button class="btn btn-outline min-h-11" type="submit">{gettext("Unlock")}</button>
                </form>
              </div>
              <div data-vault-open hidden class="mt-3 grid gap-3">
                <div class="grid gap-2">
                  <input
                    class="input input-bordered w-full"
                    name="local_title"
                    placeholder={gettext("Title")}
                  />
                  <textarea
                    class="textarea textarea-bordered w-full"
                    name="local_body"
                    rows="4"
                    placeholder={gettext("Note that stays on this device")}
                  ></textarea>
                  <div class="flex flex-wrap gap-2">
                    <button type="button" class="btn btn-primary btn-sm min-h-11" data-vault-add>
                      {gettext("Save on device")}
                    </button>
                    <button type="button" class="btn btn-ghost btn-sm min-h-11" data-vault-export>
                      {gettext("Encrypted backup")}
                    </button>
                  </div>
                </div>
                <div data-vault-list id="device-vault-list" class="grid gap-2"></div>
                <div data-local-reader hidden class="rounded-2xl border border-base-300 p-3">
                  <p data-local-title class="font-semibold"></p>
                  <pre data-local-body class="mt-2 whitespace-pre-wrap text-sm"></pre>
                </div>
              </div>
            </section>

            <div
              :if={@view == "all" and @import_open?}
              id="markdown-import-box"
              class="ntg-list-card"
            >
              <.form
                for={to_form(%{"title" => "", "body" => ""}, as: :markdown)}
                id="markdown-import-form"
                phx-submit="import_markdown"
                class="grid gap-3"
              >
                <.input name="markdown[title]" label="Başlık" placeholder="İsteğe bağlı" />
                <.input
                  name="markdown[body]"
                  type="textarea"
                  label="Markdown"
                  rows="8"
                  placeholder="# Başlık"
                  required
                />
                <button type="submit" class="btn btn-primary w-fit min-h-11">Not olarak aktar</button>
              </.form>
            </div>
          </details>
        </section>
      <% end %>

      <div
        :if={@md_mirror_open? && @note}
        id="md-mirror-sheet"
        class="ntg-sheet-backdrop"
        phx-click="close_md_mirror"
      >
        <div
          class="ntg-sheet"
          id="md-mirror-sheet-panel"
          role="dialog"
          aria-label="MD kopyası"
          phx-click-away="close_md_mirror"
        >
          <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
          <p class="text-sm font-semibold">MD kopyası</p>
          <p class="mt-1 text-xs opacity-60">
            İstersen bu not MD olarak sunucuda ve laptopta durur. Kaynak kayıt veritabanıdır.
            Şifre bloğu dosyaya yazılmaz. Her klasörde DOX AGENTS.md sözleşmesi durur.
          </p>
          <div class="mt-4 grid gap-2">
            <button
              id="md-mirror-enable"
              type="button"
              class="btn btn-primary min-h-11"
              phx-click="set_md_mirror"
              phx-value-enabled={if(@note.md_mirror, do: "false", else: "true")}
              phx-value-folder={@note.md_folder || "notlar"}
            >
              {if @note.md_mirror, do: "MD kopyasını kapat", else: "MD kopyasını aç"}
            </button>
            <p class="text-xs font-semibold uppercase tracking-wide opacity-50">Klasör</p>
            <div id="md-mirror-folders" class="grid grid-cols-3 gap-2">
              <button
                :for={folder <- MdMirror.folders()}
                id={"md-mirror-folder-#{folder}"}
                type="button"
                class={["btn btn-sm min-h-11", @note.md_folder == folder && "btn-primary"]}
                phx-click="set_md_mirror"
                phx-value-enabled="true"
                phx-value-folder={folder}
              >
                {MdMirror.folder_label(folder)}
              </button>
            </div>
            <button
              id="md-mirror-pick-folder"
              type="button"
              class="btn btn-outline min-h-11"
              data-md-pick-folder
            >
              Laptop klasörü seç
            </button>
            <.link
              id="md-mirror-download"
              href={~p"/admin/notingen/n/#{@note.id}/md"}
              class="btn btn-ghost min-h-11"
            >
              MD indir
            </.link>
          </div>
        </div>
      </div>

      <div
        :if={@action_note}
        id="note-actions"
        class="ntg-sheet-backdrop"
        phx-click="close_note_actions"
      >
        <div
          class="ntg-sheet ntg-sheet-rise"
          id="note-actions-panel"
          phx-click-away="close_note_actions"
        >
          <div class="mx-auto mb-3 h-1 w-10 rounded-full bg-base-300"></div>
          <p class="mb-3 line-clamp-2 text-sm font-semibold">{@action_note.title}</p>
          <div class="grid gap-1">
            <button
              id={"sheet-open-#{@action_note.id}"}
              type="button"
              class="ntg-menu-item"
              phx-click="open"
              phx-value-id={@action_note.id}
            >
              <.icon name="hero-document-text" class="size-4 opacity-70" />
              {gettext("Open")}
            </button>
            <button
              id={"sheet-pin-#{@action_note.id}"}
              type="button"
              class="ntg-menu-item"
              phx-click="toggle_pin"
              phx-value-id={@action_note.id}
            >
              <.icon name="hero-bookmark" class="size-4 opacity-70" />
              {if @action_note.pinned, do: gettext("Unpin"), else: gettext("Pin")}
            </button>
            <button
              id={"sheet-delete-#{@action_note.id}"}
              type="button"
              class="ntg-menu-item text-error"
              phx-click="delete_note"
              phx-value-id={@action_note.id}
              data-confirm="Bu not silinsin mi?"
            >
              <.icon name="hero-trash" class="size-4 opacity-70" />
              {gettext("Delete")}
            </button>
          </div>
        </div>
      </div>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp maybe_push_md_mirror(socket, %{md_mirror: true} = note) do
    push_event(
      socket,
      "md-mirror:write",
      MdMirror.laptop_payload(socket.assigns.current_user.id, note)
    )
  end

  defp maybe_push_md_mirror(socket, _note), do: socket

  defp note_has_password?(user_id, note_id) do
    Content.list_blocks(user_id, note_id)
    |> Enum.any?(fn b -> b.type == "password" or b.shareable == false end)
  end

  defp view_title("reminders"), do: gettext("Reminders")
  defp view_title("links"), do: gettext("Links")
  defp view_title("passwords"), do: gettext("Passwords")
  defp view_title("domains"), do: gettext("Domains")
  defp view_title(_), do: gettext("Notes")

  defp untitled_title, do: gettext("Untitled")

  defp template_title(%{slug: "alisveris"}), do: gettext("Shopping list")
  defp template_title(%{slug: "yapilacaklar"}), do: gettext("Todos")
  defp template_title(%{slug: "gunluk"}), do: gettext("Journal")
  defp template_title(%{slug: "toplanti"}), do: gettext("Meeting note")
  defp template_title(%{slug: "sap-erisim"}), do: gettext("SAP access / support")
  defp template_title(%{title: title}), do: title
  defp template_title(_), do: gettext("Template")

  defp capability_flags(user_id) do
    %{
      live_triggers: Capabilities.enabled?(user_id, "live_triggers"),
      guest_approvals: Capabilities.enabled?(user_id, "guest_approvals"),
      emergency_vault: Capabilities.enabled?(user_id, "emergency_vault"),
      nodeingen_proofs: Capabilities.enabled?(user_id, "nodeingen_proofs"),
      erp_webhooks: Capabilities.enabled?(user_id, "erp_webhooks")
    }
  end
end
