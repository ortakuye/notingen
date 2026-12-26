defmodule EAnyPanelWeb.CoachLive do
  @moduledoc """
  Note-simple group notebook: add a name, give homework, glance at progress.
  Works for futbol by default and any other activity_slug.
  """
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Coach
  alias EAnyPanel.SkillPath

  @impl true
  def mount(params, _session, socket) do
    user = socket.assigns.current_user

    cond do
      not EAnyPanel.Accounts.personal_workspace?(user) ->
        {:ok,
         socket
         |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
         |> redirect(to: "/admin/dashboard")}

      socket.assigns.live_action == :invite ->
        {:ok, mount_invite(socket, user, params)}

      not SkillPath.enabled?(user.id) and Coach.joined_rosters(user.id) == [] ->
        {:ok,
         socket
         |> put_flash(:error, "Gelişim Yolu kapalı. Modüller’den aç.")
         |> redirect(to: "/admin/notingen/moduller")}

      true ->
        {:ok, mount_group(socket, user, params)}
    end
  end

  @impl true
  def handle_params(params, _uri, socket) do
    {:noreply, apply_params(socket, params)}
  end

  @impl true
  def handle_event("set_role", %{"role" => role}, socket) do
    case Coach.update_roster(
           socket.assigns.current_user.id,
           %{"role" => role},
           socket.assigns.activity_slug,
           socket.assigns.track_slug
         ) do
      {:ok, _} -> {:noreply, refresh(socket)}
      _ -> {:noreply, put_flash(socket, :error, "Rol kaydedilemedi.")}
    end
  end

  def handle_event("rename_roster", %{"roster" => %{"name" => name}}, socket) do
    case Coach.update_roster(
           socket.assigns.current_user.id,
           %{"name" => name},
           socket.assigns.activity_slug,
           socket.assigns.track_slug
         ) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Grup adı kaydedildi.") |> refresh()}
      _ -> {:noreply, put_flash(socket, :error, "Ad kaydedilemedi.")}
    end
  end

  def handle_event("add_member", %{"member" => params}, socket) do
    case Coach.add_member(
           socket.assigns.current_user.id,
           params,
           socket.assigns.activity_slug,
           socket.assigns.track_slug
         ) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Kaydedildi.") |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "İsim yazman yeter.")}
    end
  end

  def handle_event("paste_members", %{"paste" => %{"text" => text}}, socket) do
    case Coach.add_members_paste(
           socket.assigns.current_user.id,
           text,
           socket.assigns.activity_slug,
           socket.assigns.track_slug
         ) do
      {:ok, %{added: n}} ->
        {:noreply, socket |> put_flash(:info, "#{n} kişi eklendi.") |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Liste eklenemedi.")}
    end
  end

  def handle_event("save_member_note", %{"member_id" => id, "note" => note}, socket) do
    case Coach.update_member(socket.assigns.current_user.id, id, %{"note" => note}) do
      {:ok, _} -> {:noreply, refresh(socket)}
      _ -> {:noreply, put_flash(socket, :error, "Not kaydedilemedi.")}
    end
  end

  def handle_event("toggle_member", %{"id" => id}, socket) do
    id = String.to_integer(id)
    selected = socket.assigns.selected_ids

    selected =
      if id in selected, do: List.delete(selected, id), else: [id | selected]

    {:noreply, assign(socket, selected_ids: selected, all_team?: false)}
  end

  def handle_event("select_all_team", _params, socket) do
    {:noreply, assign(socket, all_team?: true, selected_ids: [])}
  end

  def handle_event("toggle_move", %{"id" => move_id}, socket) do
    selected = socket.assigns.selected_moves

    selected =
      if move_id in selected, do: List.delete(selected, move_id), else: [move_id | selected]

    {:noreply, assign(socket, selected_moves: selected)}
  end

  def handle_event("give_assignment", %{"homework" => params}, socket) do
    attrs =
      params
      |> Map.put("move_ids", socket.assigns.selected_moves)
      |> Map.put("all", socket.assigns.all_team? or socket.assigns.selected_ids == [])
      |> Map.put("member_ids", socket.assigns.selected_ids)
      |> Map.put("save_note", params["save_note"] || "true")

    case Coach.give_assignment(
           socket.assigns.current_user.id,
           attrs,
           socket.assigns.activity_slug,
           socket.assigns.track_slug
         ) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(selected_moves: [], selected_ids: [], all_team?: true)
         |> put_flash(:info, "Ödev verildi.")
         |> refresh()}

      {:error, :no_members} ->
        {:noreply, put_flash(socket, :error, "Önce bir isim ekle.")}

      _ ->
        {:noreply, put_flash(socket, :error, "Ödev yaz veya hareket seç.")}
    end
  end

  def handle_event("set_status", params, socket) do
    id = params["id"] || params["assignment_id"]

    case Coach.update_assignment_status(socket.assigns.current_user.id, id, %{
           "status" => params["status"],
           "feedback" => params["feedback"]
         }) do
      {:ok, _} -> {:noreply, refresh(socket)}
      _ -> {:noreply, put_flash(socket, :error, "Durum güncellenemedi.")}
    end
  end

  def handle_event("filter", %{"filter" => filter}, socket) do
    {:noreply, socket |> assign(filter: filter) |> refresh()}
  end

  def handle_event("join_invite", %{"join" => params}, socket) do
    case Coach.join_invite(socket.assigns.current_user.id, socket.assigns.invite_code, params) do
      {:ok, %{owner: true, roster: roster}} ->
        {:noreply,
         push_navigate(socket,
           to: ~p"/admin/notingen/gelisim/grup/#{roster.activity_slug}"
         )}

      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Gruba katıldın.") |> refresh_invite()}

      _ ->
        {:noreply, put_flash(socket, :error, "Davet kullanılamadı.")}
    end
  end

  def handle_event("validate", _params, socket), do: {:noreply, socket}

  @impl true
  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="gelisim"
      title={@page_title}
      show_fab={false}
    >
      <%= if @live_action == :invite do %>
        <.invite_panel
          preview={@preview}
          join_form={@join_form}
          joined={@joined}
          my_assignments={@my_assignments}
        />
      <% else %>
        <.group_panel
          roster={@roster}
          meta={@meta}
          roles={@roles}
          members={@members}
          batches={@batches}
          moves={@moves}
          filter={@filter}
          selected_ids={@selected_ids}
          selected_moves={@selected_moves}
          all_team?={@all_team?}
          member_form={@member_form}
          paste_form={@paste_form}
          homework_form={@homework_form}
          roster_form={@roster_form}
          can_manage?={@can_manage?}
        />
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp invite_panel(assigns) do
    ~H"""
    <section id="coach-invite" class="skill-shell coach-shell">
      <p :if={!@preview} id="coach-invite-missing">Davet bulunamadı.</p>
      <div :if={@preview} class="grid gap-3">
        <header id="coach-invite-card" class="coach-card">
          <p class="skill-path-kicker">{@preview.activity_slug}</p>
          <h1 class="text-xl font-bold">{@preview.name}</h1>
          <p class="text-sm opacity-70">Tek satır ad ve rol yeter. Ağır kayıt yok.</p>
        </header>

        <.form
          :if={!@joined}
          for={@join_form}
          id="coach-join-form"
          phx-submit="join_invite"
          class="grid gap-2"
        >
          <.input field={@join_form[:name]} type="text" label="Adın" />
          <div id="coach-join-roles" class="coach-role-row">
            <label :for={role <- EAnyPanel.Coach.roles()} class="coach-role-chip">
              <input type="radio" name="join[role]" value={role} checked={role == "oyuncu"} />
              {EAnyPanel.Coach.role_label(role)}
            </label>
          </div>
          <button id="coach-join-submit" type="submit" class="btn btn-primary min-h-11">Katıl</button>
        </.form>

        <div :if={@joined} id="coach-my-homework" class="grid gap-2">
          <p class="text-sm font-semibold">Ödevlerin</p>
          <article
            :for={item <- @my_assignments}
            id={"coach-my-assignment-#{item.id}"}
            class="coach-card"
          >
            <p class="font-semibold">{item.title}</p>
            <p class="text-sm opacity-70">{item.status_label}</p>
            <div class="coach-status-row">
              <button
                id={"coach-my-done-#{item.id}"}
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={item.id}
                phx-value-status="done"
              >
                Tamamladı
              </button>
              <button
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={item.id}
                phx-value-status="pending"
              >
                Bekliyor
              </button>
              <button
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={item.id}
                phx-value-status="struggled"
              >
                Zorlandı
              </button>
            </div>
          </article>
        </div>
      </div>
    </section>
    """
  end

  defp group_panel(assigns) do
    ~H"""
    <section id="coach-home" class="skill-shell coach-shell">
      <header id="coach-hero" class="coach-card">
        <p class="skill-path-kicker">{@meta.label} · Grup</p>
        <.form
          for={@roster_form}
          id="coach-roster-form"
          phx-submit="rename_roster"
          class="coach-rename"
        >
          <input
            id="coach-roster-name"
            type="text"
            name="roster[name]"
            value={@roster.name}
            class="skill-quick-input"
          />
          <button id="coach-roster-save" type="submit" class="btn min-h-11">Kaydet</button>
        </.form>
        <div id="coach-role-picker" class="coach-role-row">
          <button
            :for={role <- @roles}
            id={"coach-role-#{role}"}
            type="button"
            class={["coach-role-chip", @roster.role == role && "is-on"]}
            phx-click="set_role"
            phx-value-role={role}
          >
            {EAnyPanel.Coach.role_label(role)}
          </button>
        </div>
        <p id="coach-invite-line" class="text-sm">
          Davet: <a id="coach-invite-link" href={@roster.invite_path}>{@roster.invite_code}</a>
        </p>
        <.link id="coach-back-path" navigate={~p"/admin/notingen/gelisim"} class="text-sm">
          Yola dön
        </.link>
      </header>

      <div :if={@can_manage?} id="coach-add" class="coach-card grid gap-2">
        <.form for={@member_form} id="coach-member-form" phx-submit="add_member" class="grid gap-2">
          <input type="hidden" name="member[role]" value="oyuncu" />
          <input
            id="coach-member-name"
            type="text"
            name="member[name]"
            class="skill-quick-input"
            placeholder={"#{@meta.member_noun} adı"}
            autocomplete="off"
          />
          <div class="coach-optional-row">
            <input
              id="coach-member-jersey"
              type="text"
              name="member[jersey_no]"
              class="skill-quick-input"
              placeholder="No"
            />
            <input
              id="coach-member-group"
              type="text"
              name="member[group_label]"
              class="skill-quick-input"
              placeholder="Yaş / yol"
            />
          </div>
          <input
            id="coach-member-note"
            type="text"
            name="member[note]"
            class="skill-quick-input"
            placeholder="Kısa not"
          />
          <button id="coach-member-save" type="submit" class="btn btn-primary min-h-11">Ekle</button>
        </.form>

        <.form for={@paste_form} id="coach-paste-form" phx-submit="paste_members" class="grid gap-2">
          <textarea
            id="coach-paste-text"
            name="paste[text]"
            class="coach-paste"
            rows="3"
            placeholder="Her satıra bir isim: Ali #10"
          ></textarea>
          <button id="coach-paste-save" type="submit" class="btn min-h-11">Listeyi ekle</button>
        </.form>
      </div>

      <div :if={@can_manage?} id="coach-homework" class="coach-card grid gap-2">
        <p class="text-sm font-semibold">Ödev ver</p>
        <div id="coach-move-picker" class="coach-move-row">
          <button
            :for={move <- Enum.take(@moves, 12)}
            id={"coach-move-#{move.id}"}
            type="button"
            class={["coach-role-chip", move.id in @selected_moves && "is-on"]}
            phx-click="toggle_move"
            phx-value-id={move.id}
          >
            {move.title}
          </button>
        </div>
        <.form
          for={@homework_form}
          id="coach-homework-form"
          phx-submit="give_assignment"
          class="grid gap-2"
        >
          <input
            id="coach-homework-title"
            type="text"
            name="homework[title]"
            class="skill-quick-input"
            placeholder="Günde 5 dk sol ayak duvar pası"
          />
          <input
            id="coach-homework-due"
            type="date"
            name="homework[due_on]"
            class="skill-quick-input"
          />
          <input
            id="coach-homework-note"
            type="text"
            name="homework[coach_note]"
            class="skill-quick-input"
            placeholder="1 satır not"
          />
          <label class="text-sm">
            <input
              id="coach-homework-save-note"
              type="checkbox"
              name="homework[save_note]"
              value="true"
              checked
            /> #{@meta.note_tag} #Antrenör notu
          </label>
          <div class="coach-status-row">
            <button
              id="coach-homework-all"
              type="button"
              class={["coach-status-btn", @all_team? && "is-on"]}
              phx-click="select_all_team"
            >
              Tüm Takım
            </button>
            <button id="coach-homework-give" type="submit" class="btn btn-primary min-h-11">
              Ödevi ver
            </button>
          </div>
        </.form>
      </div>

      <div id="coach-filters" class="coach-role-row">
        <button
          id="coach-filter-all"
          type="button"
          class={["coach-role-chip", @filter == "all" && "is-on"]}
          phx-click="filter"
          phx-value-filter="all"
        >
          Tümü
        </button>
        <button
          id="coach-filter-pending"
          type="button"
          class={["coach-role-chip", @filter == "pending" && "is-on"]}
          phx-click="filter"
          phx-value-filter="pending"
        >
          Bekleyenler
        </button>
        <button
          id="coach-filter-done"
          type="button"
          class={["coach-role-chip", @filter == "done" && "is-on"]}
          phx-click="filter"
          phx-value-filter="done"
        >
          Tamamlayanlar
        </button>
      </div>

      <div id="coach-members" class="grid gap-2">
        <p :if={@members == []} id="coach-members-empty" class="text-sm opacity-70">
          İlk ismi yaz, grup defteri açılsın.
        </p>
        <article
          :for={member <- @members}
          id={"coach-member-#{member.id}"}
          class="coach-card"
        >
          <div class="flex items-start justify-between gap-2">
            <div>
              <p class="font-semibold">
                {member.name}
                <span :if={member.jersey_no}> #{member.jersey_no}</span>
              </p>
              <p class="text-sm opacity-70">
                {member.role_label} · {member.progress_label}
              </p>
              <p :if={member.last_title} class="text-sm opacity-70">Son: {member.last_title}</p>
            </div>
            <button
              :if={@can_manage?}
              id={"coach-pick-#{member.id}"}
              type="button"
              class={["coach-status-btn", member.id in @selected_ids && "is-on"]}
              phx-click="toggle_member"
              phx-value-id={member.id}
            >
              Seç
            </button>
          </div>
          <form
            :if={@can_manage?}
            id={"coach-member-note-form-#{member.id}"}
            phx-submit="save_member_note"
            class="coach-rename"
          >
            <input type="hidden" name="member_id" value={member.id} />
            <input
              id={"coach-member-note-#{member.id}"}
              type="text"
              name="note"
              value={member.note}
              class="skill-quick-input"
              placeholder="Antrenör notu"
            />
            <button type="submit" class="btn min-h-11">Not</button>
          </form>
        </article>
      </div>

      <div id="coach-batches" class="grid gap-2">
        <article
          :for={batch <- @batches}
          id={"coach-batch-#{batch.batch_uid}"}
          class="coach-card grid gap-2"
        >
          <p class="font-semibold">{batch.title}</p>
          <p :if={batch.due_on} class="text-sm opacity-70">{batch.due_on}</p>
          <p :if={batch.coach_note} class="text-sm">{batch.coach_note}</p>
          <div
            :for={row <- batch.members}
            id={"coach-assignment-#{row.id}"}
            class="coach-assignment-row"
          >
            <p class="text-sm font-semibold">{row.member_name} · {row.status_label}</p>
            <div class="coach-status-row">
              <button
                id={"coach-status-done-#{row.id}"}
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={row.id}
                phx-value-status="done"
              >
                Tamamladı
              </button>
              <button
                id={"coach-status-pending-#{row.id}"}
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={row.id}
                phx-value-status="pending"
              >
                Bekliyor
              </button>
              <button
                id={"coach-status-struggled-#{row.id}"}
                type="button"
                class="coach-status-btn"
                phx-click="set_status"
                phx-value-id={row.id}
                phx-value-status="struggled"
              >
                Zorlandı
              </button>
            </div>
            <form id={"coach-feedback-form-#{row.id}"} phx-submit="set_status" class="coach-rename">
              <input type="hidden" name="assignment_id" value={row.id} />
              <input type="hidden" name="status" value={row.status} />
              <input
                id={"coach-feedback-#{row.id}"}
                type="text"
                name="feedback"
                value={row.feedback}
                class="skill-quick-input"
                placeholder="1 satır geri bildirim"
              />
              <button type="submit" class="btn min-h-11">Yaz</button>
            </form>
          </div>
        </article>
      </div>
    </section>
    """
  end

  defp mount_group(socket, user, params) do
    activity =
      params["activity_slug"] ||
        Coach.activity_from_pack(SkillPath.active_pack_id(user.id))

    socket
    |> assign(
      current_scope: %{user: user},
      page_title: "Grup",
      live_action: :index,
      activity_slug: Coach.normalize_activity(activity),
      track_slug: Coach.normalize_track(params["track_slug"]),
      filter: "all",
      selected_ids: [],
      selected_moves: [],
      all_team?: true,
      invite_code: nil,
      preview: nil,
      joined: false,
      my_assignments: []
    )
    |> refresh()
  end

  defp mount_invite(socket, user, params) do
    socket
    |> assign(
      current_scope: %{user: user},
      page_title: "Davet",
      live_action: :invite,
      invite_code: params["code"],
      preview: nil,
      joined: false,
      my_assignments: [],
      join_form: to_form(%{"name" => user.display_name || "", "role" => "oyuncu"}, as: :join)
    )
    |> refresh_invite()
  end

  defp apply_params(socket, params) do
    cond do
      socket.assigns.live_action == :invite ->
        socket
        |> assign(invite_code: params["code"] || socket.assigns.invite_code)
        |> refresh_invite()

      true ->
        activity = params["activity_slug"] || socket.assigns.activity_slug

        socket
        |> assign(
          activity_slug: Coach.normalize_activity(activity),
          track_slug: Coach.normalize_track(params["track_slug"] || socket.assigns[:track_slug])
        )
        |> refresh()
    end
  end

  defp refresh(socket) do
    user_id = socket.assigns.current_user.id
    activity = socket.assigns.activity_slug
    track = socket.assigns.track_slug
    meta = Coach.activity_meta(activity)

    roster_result =
      if SkillPath.enabled?(user_id) do
        Coach.ensure_roster(user_id, activity, track)
      else
        case Coach.progress(user_id, activity, track) do
          {:ok, payload} -> {:ok, payload.roster}
          other -> other
        end
      end

    case roster_result do
      {:ok, roster} ->
        roster_map =
          if is_struct(roster, EAnyPanel.Coach.Roster), do: Coach.roster_map(roster), else: roster

        {:ok, members} = Coach.list_members(user_id, activity, track)

        {:ok, batches} =
          Coach.list_assignments(user_id, activity, track, filter: socket.assigns.filter)

        members = filter_members(members, socket.assigns.filter)

        assign(socket,
          roster: roster_map,
          meta: meta,
          roles: Coach.roles(),
          members: members,
          batches: batches,
          moves: Coach.moves_for(activity),
          can_manage?: true,
          member_form: to_form(%{}, as: :member),
          paste_form: to_form(%{}, as: :paste),
          homework_form: to_form(%{}, as: :homework),
          roster_form: to_form(%{"name" => roster_map.name}, as: :roster),
          page_title: roster_map.name
        )

      _ ->
        socket
        |> put_flash(:error, "Grup açılamadı.")
        |> redirect(to: "/admin/notingen/moduller")
    end
  end

  defp refresh_invite(socket) do
    code = socket.assigns.invite_code

    case Coach.invite_preview(code) do
      {:ok, preview} ->
        joined =
          Enum.any?(Coach.joined_rosters(socket.assigns.current_user.id), fn row ->
            row.roster.invite_code == preview.invite_code
          end)

        assign(socket,
          preview: preview,
          joined: joined,
          my_assignments: Coach.my_assignments(socket.assigns.current_user.id)
        )

      _ ->
        assign(socket, preview: nil, joined: false, my_assignments: [])
    end
  end

  defp filter_members(members, "pending") do
    Enum.filter(members, fn m -> m.total_count > 0 and m.done_count < m.total_count end)
  end

  defp filter_members(members, "done") do
    Enum.filter(members, fn m -> m.total_count > 0 and m.done_count == m.total_count end)
  end

  defp filter_members(members, _), do: members
end
