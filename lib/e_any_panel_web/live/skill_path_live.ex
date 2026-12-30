defmodule EAnyPanelWeb.SkillPathLive do
  @moduledoc """
  Gelişim Yolu. Primary surface is a Duolingo-like path.
  Actions stay as light as a note: one line, photo, short video, tap a move.
  """
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.SkillPath
  alias EAnyPanel.SkillPath.Packs
  alias EAnyPanelWeb.SkillPathComponents, as: UI

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    cond do
      not EAnyPanel.Accounts.personal_workspace?(user) ->
        {:ok,
         socket
         |> put_flash(:error, "Bu kişisel alana yalnızca yönetici erişebilir.")
         |> redirect(to: "/admin/dashboard")}

      not SkillPath.enabled?(user.id) ->
        {:ok,
         socket
         |> put_flash(:error, "Gelişim Yolu kapalı. Modüller’den aç.")
         |> redirect(to: "/admin/notingen/moduller")}

      true ->
        pack_id = SkillPath.active_pack_id(user.id)
        {:ok, profile} = SkillPath.ensure_profile(user.id, pack_id)
        pack = SkillPath.pack(pack_id)

        {:ok,
         socket
         |> assign(
           current_scope: %{user: user},
           page_title: "Gelişim Yolu",
           pack: pack,
           profile: profile,
           session: nil,
           env: default_env(pack),
           duration: 15,
           move: nil,
           custom_media: nil,
           attempt_url: "",
           attempt_nonce: 0,
           nutrition_note_nonce: 0,
           struggle_help: nil,
           weak_foot_message: nil
         )
         |> allow_upload(:capture,
           accept: ~w(.jpg .jpeg .png .webp .mp4 .mov .webm),
           max_entries: 1,
           max_file_size: EAnyPanel.SkillPath.Media.max_photo_bytes()
         )
         |> allow_upload(:submission,
           accept: ~w(.jpg .jpeg .png .webp .mp4 .mov .webm),
           max_entries: 1,
           max_file_size: EAnyPanel.SkillPath.Media.max_upload_bytes()
         )
         |> refresh()}
    end
  end

  @impl true
  def handle_params(params, _uri, socket) do
    socket =
      socket
      |> maybe_choose_pack(params)
      |> apply_action(socket.assigns.live_action, params)

    {:noreply, socket}
  end

  defp maybe_choose_pack(socket, %{"pack" => pack_id}) when is_binary(pack_id) do
    if pack_id != socket.assigns.pack.id do
      case SkillPath.choose_pack(socket.assigns.current_user.id, pack_id) do
        {:ok, %{pack: pack}} ->
          socket
          |> assign(
            pack: pack,
            env: default_env(pack),
            session: nil,
            struggle_help: nil,
            move: nil
          )
          |> refresh()

        _ ->
          socket
      end
    else
      socket
    end
  end

  defp maybe_choose_pack(socket, _), do: socket

  defp apply_action(socket, :move, %{"move_id" => move_id}) do
    pack = socket.assigns.pack

    {pack, move} =
      case Packs.move(pack, move_id) do
        nil ->
          case Packs.find_move(move_id) do
            {found_pack, found_move} -> {found_pack, found_move}
            _ -> {pack, nil}
          end

        found ->
          {pack, found}
      end

    socket
    |> assign(pack: pack, move: move, page_title: (move && move.title) || "Hareket")
    |> assign(
      custom_media:
        move &&
          SkillPath.move_media(
            socket.assigns.current_user.id,
            move.id,
            pack.id
          )
    )
  end

  defp apply_action(socket, action, _params) do
    title =
      case action do
        :profile -> "Profil"
        :idols -> "İdol kartları"
        :league -> "İdol Ligi"
        :workout -> "Antrenman"
        :library -> "Hareketler"
        :log -> "Hızlı not"
        :review -> "İnceleme"
        :challenge -> "Haftanın hareketi"
        :nutrition -> "Beslenme"
        _ -> "Gelişim Yolu"
      end

    assign(socket, page_title: title, move: nil)
  end

  @impl true
  def handle_event("quick_log", %{"log" => params}, socket) do
    params = maybe_put_capture(socket, params)

    case SkillPath.log_practice(socket.assigns.current_user.id, params, pack_id(socket)) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Not kaydedildi.") |> refresh()}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Not kaydedilemedi.")}
    end
  end

  def handle_event("save_profile", %{"profile" => params}, socket) do
    case SkillPath.save_profile(socket.assigns.current_user.id, params, pack_id(socket)) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Profil notu güncellendi.") |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Profil kaydedilemedi.")}
    end
  end

  def handle_event("choose_idol", %{"id" => idol_id}, socket) do
    case SkillPath.choose_idol(socket.assigns.current_user.id, idol_id, pack_id(socket)) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "İdol seçildi.") |> refresh()}
      _ -> {:noreply, put_flash(socket, :error, "İdol seçilemedi.")}
    end
  end

  def handle_event("choose_idol_path", %{"id" => path_id}, socket) do
    case SkillPath.choose_idol_path(socket.assigns.current_user.id, path_id, pack_id(socket)) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(struggle_help: nil)
         |> put_flash(:info, "Yol seçildi. İlk hareket çok basit.")
         |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Yol seçilemedi.")}
    end
  end

  def handle_event("choose_pack", %{"id" => pack_id}, socket) do
    case SkillPath.choose_pack(socket.assigns.current_user.id, pack_id) do
      {:ok, %{pack: pack}} ->
        {:noreply,
         socket
         |> assign(
           pack: pack,
           env: default_env(pack),
           session: nil,
           struggle_help: nil,
           move: nil
         )
         |> put_flash(:info, "#{pack.label} yolu açıldı.")
         |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Yol seçilemedi.")}
    end
  end

  def handle_event("hero_action", params, socket) do
    node_id = params["node_id"]
    intent = params["intent"] || "done"
    user_id = socket.assigns.current_user.id
    pack_id = pack_id(socket)

    result =
      case intent do
        "struggle" -> SkillPath.mark_move_struggle(user_id, node_id, params, pack_id)
        _ -> SkillPath.mark_move_done(user_id, node_id, params, pack_id)
      end

    case {intent, result} do
      {"struggle", {:ok, payload}} ->
        {:noreply,
         socket
         |> assign(struggle_help: payload.easier)
         |> put_flash(:info, payload.message)
         |> refresh()}

      {_, {:ok, payload}} ->
        msg =
          cond do
            payload.mastered? ->
              "Harika! 3 yıldız. Sıradaki harekete geçebilirsin."

            socket.assigns.pack.id == "fitness" and payload[:target_label] ->
              "Yıldızın arttı. #{payload.target_label}"

            true ->
              "Yıldızın arttı. İstersen yarın yine dene."
          end

        {:noreply, socket |> assign(struggle_help: nil) |> put_flash(:info, msg) |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Kayıt alınamadı.")}
    end
  end

  def handle_event("hero_advance", %{"id" => node_id}, socket) do
    case SkillPath.advance_move(socket.assigns.current_user.id, node_id, pack_id(socket)) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(struggle_help: nil)
         |> put_flash(:info, "Sonraki harekete geçtik.")
         |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "İlerlenemedi.")}
    end
  end

  def handle_event("set_reminder", %{"id" => node_id, "days" => days}, socket) do
    case SkillPath.set_reminder_days(
           socket.assigns.current_user.id,
           node_id,
           days,
           pack_id(socket)
         ) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "Hatırlatıcı ayarlandı.") |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Hatırlatıcı ayarlanamadı.")}
    end
  end

  def handle_event("nutrition_toggle", %{"id" => item_id}, socket) do
    activity = nutrition_activity(socket)

    case SkillPath.toggle_nutrition(socket.assigns.current_user.id, item_id, activity) do
      {:ok, _} ->
        {:noreply, refresh(socket)}

      _ ->
        {:noreply, put_flash(socket, :error, "Kayıt alınamadı.")}
    end
  end

  def handle_event("nutrition_note", params, socket) do
    note = get_in(params, ["nutrition", "note"]) || params["note"] || ""

    activity = nutrition_activity(socket)

    case SkillPath.save_nutrition_note(
           socket.assigns.current_user.id,
           %{"note" => note, "activity" => activity}
         ) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign(:nutrition_note_nonce, socket.assigns.nutrition_note_nonce + 1)
         |> put_flash(:info, "Beslenme notu kaydedildi.")
         |> refresh()}

      {:error, :empty} ->
        {:noreply, put_flash(socket, :error, "Önce bir madde işaretle veya kısa not yaz.")}

      _ ->
        {:noreply, put_flash(socket, :error, "Not kaydedilemedi.")}
    end
  end

  def handle_event("weak_foot", _, socket) do
    case SkillPath.weak_foot_checkin(socket.assigns.current_user.id, pack_id(socket)) do
      {:ok, payload} ->
        {:noreply, socket |> assign(weak_foot_message: payload.message) |> refresh()}

      _ ->
        {:noreply, put_flash(socket, :error, "Kayıt alınamadı.")}
    end
  end

  def handle_event("set_env", %{"id" => env}, socket) do
    {:noreply, assign(socket, env: env)}
  end

  def handle_event("set_duration", %{"min" => min}, socket) do
    {:noreply, assign(socket, duration: String.to_integer(min))}
  end

  def handle_event("generate", _, socket) do
    case SkillPath.generate_session(
           socket.assigns.current_user.id,
           %{
             "environment" => socket.assigns.env,
             "duration" => socket.assigns.duration
           },
           pack_id(socket)
         ) do
      {:ok, session} -> {:noreply, assign(socket, session: session)}
      _ -> {:noreply, put_flash(socket, :error, "Seans üretilemedi.")}
    end
  end

  def handle_event("complete_session", _, socket) do
    case socket.assigns.session do
      nil ->
        {:noreply, socket}

      session ->
        case SkillPath.complete_session(
               socket.assigns.current_user.id,
               session,
               pack_id(socket)
             ) do
          {:ok, _} ->
            {:noreply,
             socket
             |> assign(session: nil)
             |> put_flash(:info, "Seans nota yazıldı.")
             |> refresh()}

          _ ->
            {:noreply, put_flash(socket, :error, "Seans kaydedilemedi.")}
        end
    end
  end

  def handle_event("practice_move", %{"id" => move_id}, socket) do
    params = %{
      "focus" => "top-surme",
      "duration_min" => "8",
      "energy" => "4",
      "note" => "Hareket pratiği",
      "source" => "move",
      "move_id" => move_id
    }

    case SkillPath.log_practice(socket.assigns.current_user.id, params, pack_id(socket)) do
      {:ok, _} -> {:noreply, socket |> put_flash(:info, "Pratik nota işlendi.") |> refresh()}
      _ -> {:noreply, put_flash(socket, :error, "Pratik kaydedilemedi.")}
    end
  end

  def handle_event("save_youtube", %{"media" => %{"youtube_url" => url}}, socket) do
    move = socket.assigns.move

    case SkillPath.save_move_media(
           socket.assigns.current_user.id,
           move.id,
           url,
           pack_id(socket)
         ) do
      {:ok, media} ->
        {:noreply,
         assign(socket, custom_media: media) |> put_flash(:info, "Video linki kaydedildi.")}

      _ ->
        {:noreply, put_flash(socket, :error, "Link kaydedilemedi.")}
    end
  end

  def handle_event("submit_attempt", params, socket) do
    drill_id = submit_drill_id(socket, params)
    capture = consume_submission(socket)

    attrs =
      params
      |> Map.get("attempt", %{})
      |> Map.merge(capture)

    case SkillPath.submit_attempt(
           socket.assigns.current_user.id,
           drill_id,
           attrs,
           pack_id(socket)
         ) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Gönderildi. İnceleme bekliyor.")
         |> assign(attempt_url: "", attempt_nonce: socket.assigns.attempt_nonce + 1)
         |> refresh()}

      {:error, :invalid_url} ->
        {:noreply, put_flash(socket, :error, "Yalnızca YouTube veya Shorts linki kabul edilir.")}

      {:error, :too_large} ->
        {:noreply, put_flash(socket, :error, "Dosya çok büyük. Daha kısa bir kayıt dene.")}

      {:error, _} ->
        {:noreply,
         put_flash(socket, :error, "Video veya fotoğraf seç, ya da YouTube linki yapıştır.")}
    end
  end

  def handle_event("review", params, socket) do
    id = params["attempt_id"] || params["id"]
    decision = params["decision"]

    case SkillPath.review_attempt(socket.assigns.current_user.id, id, decision, %{
           "stars" => params["stars"],
           "feedback" => params["feedback"],
           "reviewer_role" => params["reviewer_role"],
           "reviewer_kind" => "human"
         }) do
      {:ok, reviewed} ->
        badge = SkillPath.attempt_json(reviewed)["approval_badge"]

        msg =
          if reviewed.status == "approved",
            do: badge || "Hareket onaylandı.",
            else: "Tekrar dene. Yavaşça bir kez daha yap."

        {:noreply, socket |> put_flash(:info, msg) |> refresh()}

      {:error, :forbidden} ->
        {:noreply, put_flash(socket, :error, "Bu kaydı göremezsin.")}

      _ ->
        {:noreply, put_flash(socket, :error, "İnceleme yapılamadı.")}
    end
  end

  def handle_event("request_ai", %{"id" => id}, socket) do
    case SkillPath.request_ai_review(socket.assigns.current_user.id, id) do
      {:ok, _} ->
        {:noreply, socket |> put_flash(:info, "AI incelemesi istendi.") |> refresh()}

      {:error, :forbidden} ->
        {:noreply, put_flash(socket, :error, "Bu kaydı göremezsin.")}

      _ ->
        {:noreply, put_flash(socket, :error, "AI incelemesi istenemedi.")}
    end
  end

  def handle_event("validate", _, socket), do: {:noreply, socket}

  defp refresh(socket) do
    user_id = socket.assigns.current_user.id
    pack_id = pack_id(socket)
    pack = SkillPath.pack(pack_id)
    profile = SkillPath.get_profile(user_id, pack_id)
    default_focus = default_focus(pack)

    assign(socket,
      pack: pack,
      profile: profile,
      card: SkillPath.player_card(user_id, pack_id),
      units: SkillPath.path(user_id, pack_id),
      history: SkillPath.history(user_id, pack_id),
      logs: SkillPath.list_logs(user_id, pack_id),
      league: SkillPath.league(pack_id),
      challenge: SkillPath.weekly_challenge(pack_id),
      reviews: SkillPath.pending_reviews(user_id),
      recent_reviews: SkillPath.recent_reviews(user_id),
      idol_paths: SkillPath.idol_paths(pack_id),
      playable_packs: SkillPath.playable_packs(),
      today_task: SkillPath.today_task(user_id, pack_id),
      reminder_queue: SkillPath.reminder_queue(user_id, pack_id),
      weak_foot_done?: EAnyPanel.SkillPath.Daily.weak_foot_done_today?(profile),
      nutrition: SkillPath.nutrition_snapshot(user_id, pack_id),
      profile_form: profile_form(profile),
      log_form:
        to_form(
          %{"focus" => default_focus, "duration_min" => "10", "energy" => "3", "note" => ""},
          as: :log
        )
    )
  end

  defp profile_form(nil), do: to_form(%{}, as: :profile)

  defp profile_form(profile) do
    to_form(profile.fields || %{}, as: :profile)
  end

  defp maybe_put_capture(socket, params) do
    Map.merge(params, consume_capture(socket))
  end

  defp consume_capture(socket), do: consume_named_upload(socket, :capture)

  defp consume_submission(socket), do: consume_named_upload(socket, :submission)

  defp consume_named_upload(socket, name) do
    uploaded =
      consume_uploaded_entries(socket, name, fn %{path: path}, entry ->
        {:ok,
         %{
           bytes: File.read!(path),
           filename: entry.client_name,
           content_type: entry.client_type
         }}
      end)

    case uploaded do
      [%{bytes: bytes, filename: filename, content_type: type} | _] ->
        %{"bytes" => bytes, "filename" => filename, "content_type" => type}

      _ ->
        %{}
    end
  end

  defp submit_drill_id(socket, params) do
    attempt = params["attempt"] || %{}

    cond do
      is_binary(attempt["node_id"]) and attempt["node_id"] != "" ->
        attempt["node_id"]

      socket.assigns.move ->
        socket.assigns.move.id

      socket.assigns.today_task && socket.assigns.today_task.step ->
        socket.assigns.today_task.step.id

      true ->
        ""
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current={@pack.id}
      title={@page_title}
      show_fab={false}
    >
      <section id="skill-home" class="skill-shell">
        <UI.hud card={@card} />

        <%= case @live_action do %>
          <% :profile -> %>
            <.profile_panel pack={@pack} form={@profile_form} history={@history} profile={@profile} />
          <% :idols -> %>
            <.idols_panel pack={@pack} card={@card} />
          <% :league -> %>
            <.league_panel league={@league} challenge={@challenge} />
          <% :workout -> %>
            <.workout_panel pack={@pack} env={@env} duration={@duration} session={@session} />
          <% :library -> %>
            <.library_panel pack={@pack} />
          <% :log -> %>
            <.log_panel pack={@pack} form={@log_form} uploads={@uploads} logs={@logs} />
          <% :review -> %>
            <.review_panel reviews={@reviews} recent_reviews={@recent_reviews} pack={@pack} />
          <% :challenge -> %>
            <.challenge_panel challenge={@challenge} />
          <% :nutrition -> %>
            <UI.nutrition_panel
              :if={@nutrition[:available?]}
              snapshot={@nutrition}
              note_nonce={@nutrition_note_nonce}
            />
            <p :if={!@nutrition[:available?]} id="nutrition-missing" class="skill-nudge">
              Bu aktivite için beslenme kartı henüz yok.
            </p>
          <% :move -> %>
            <.move_panel
              :if={@move}
              move={@move}
              custom_media={@custom_media}
              uploads={@uploads}
              pack={@pack}
              attempt_url={@attempt_url}
              attempt_nonce={@attempt_nonce}
            />
            <p :if={!@move} id="move-missing">Hareket bulunamadı.</p>
          <% _ -> %>
            <.path_panel
              units={@units}
              profile={@profile}
              logs={@logs}
              log_form={@log_form}
              uploads={@uploads}
              pack={@pack}
              playable_packs={@playable_packs}
              idol_paths={@idol_paths}
              today_task={@today_task}
              reminder_queue={@reminder_queue}
              struggle_help={@struggle_help}
              weak_foot_done?={@weak_foot_done?}
              weak_foot_message={@weak_foot_message}
              nutrition={@nutrition}
              reviews={@reviews}
              attempt_url={@attempt_url}
              attempt_nonce={@attempt_nonce}
            />
        <% end %>

        <nav id="skill-dock" class="skill-dock" aria-label="Hızlı işlem">
          <.link id="dock-path" navigate={~p"/admin/notingen/gelisim"} class="skill-dock-btn">
            Yol
          </.link>
          <.link id="dock-log" navigate={~p"/admin/notingen/gelisim/kayit"} class="skill-dock-btn">
            Not
          </.link>
          <.link
            id="dock-library"
            navigate={~p"/admin/notingen/gelisim/kutuphane"}
            class="skill-dock-btn"
          >
            Kartlar
          </.link>
          <.link
            id="dock-review"
            navigate={~p"/admin/notingen/gelisim/inceleme"}
            class="skill-dock-btn"
          >
            İncele
          </.link>
          <.link
            id="dock-profile"
            navigate={~p"/admin/notingen/gelisim/profil"}
            class="skill-dock-btn"
          >
            Ben
          </.link>
        </nav>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp path_panel(assigns) do
    ~H"""
    <div id="skill-path-home" class="grid gap-3">
      <UI.track_picker packs={@playable_packs} active_id={@pack.id} />
      <.link
        id="coach-open"
        navigate={~p"/admin/notingen/gelisim/antrenor"}
        class="skill-hud-chip"
      >
        Antrenör
      </.link>
      <UI.idol_path_picker
        paths={@idol_paths}
        active_id={
          (@profile && @profile.active_idol_path) || EAnyPanel.SkillPath.Packs.default_path_id(@pack)
        }
        kicker={if(@pack.id == "fitness", do: "Nerede çalışacaksın?", else: "İdol yolu")}
        picker_id={if(@pack.id == "fitness", do: "fitness-path-picker", else: "idol-path-picker")}
      />
      <UI.today_hero task={@today_task} struggle_help={@struggle_help} pack={@pack} />
      <UI.submission_form
        :if={@today_task && @today_task.step}
        uploads={@uploads}
        attempt_url={@attempt_url}
        attempt_nonce={@attempt_nonce}
        node_id={@today_task.step.id}
        form_id="today-attempt-form"
      />
      <UI.pending_strip reviews={@reviews} />
      <UI.reminder_queue items={@reminder_queue} />
      <UI.weak_foot_spark
        :if={@pack.id == "football"}
        done?={@weak_foot_done?}
        message={@weak_foot_message}
      />
      <UI.nutrition_home :if={@nutrition[:available?]} snapshot={@nutrition} />
      <p :if={!profile_ready?(@profile, @pack)} id="skill-profile-nudge" class="skill-nudge">
        <.link navigate={~p"/admin/notingen/gelisim/profil"}>
          Profilini bir kez yaz, yol açılsın.
        </.link>
      </p>
      <form id="skill-quick-log" phx-submit="quick_log" phx-change="validate" class="skill-quick">
        <input type="hidden" name="log[focus]" value={default_focus(@pack)} />
        <input type="hidden" name="log[duration_min]" value="10" />
        <input type="hidden" name="log[energy]" value="3" />
        <input type="hidden" name="log[source]" value="quick" />
        <input
          id="skill-quick-note"
          type="text"
          name="log[note]"
          class="skill-quick-input"
          placeholder="1 satır antrenman notu"
          autocomplete="off"
        />
        <label id="skill-quick-photo" class="skill-icon-btn" title="Foto">
          <.live_file_input upload={@uploads.capture} class="sr-only" /> Foto
        </label>
        <button id="skill-quick-save" type="submit" class="btn btn-primary min-h-11">Kaydet</button>
      </form>
      <UI.path units={@units} pack={@pack} />
      <div id="skill-recent-notes" class="grid gap-2">
        <p class="text-xs font-semibold opacity-70">Son notlar</p>
        <.link
          :for={log <- @logs}
          id={"skill-log-#{log.id}"}
          navigate={
            if(log.note_id,
              do: ~p"/admin/notingen/n/#{log.note_id}",
              else: ~p"/admin/notingen/gelisim"
            )
          }
          class="skill-note-row"
        >
          {log.focus} · {log.duration_min} dk · {log.note}
        </.link>
      </div>
    </div>
    """
  end

  defp profile_panel(assigns) do
    ~H"""
    <div id="skill-profile" class="grid gap-3">
      <.form for={@form} id="skill-profile-form" phx-submit="save_profile" class="grid gap-1">
        <%= for field <- @pack.profile_fields, field.type != "hidden" do %>
          <%= if field.type == "select" do %>
            <.input
              field={@form[field.id]}
              type="select"
              label={field.label}
              options={field.options}
            />
          <% else %>
            <.input
              field={@form[field.id]}
              type={if(field.type == "number", do: "number", else: "text")}
              label={field.label}
            />
          <% end %>
        <% end %>
        <button id="skill-profile-save" type="submit" class="btn btn-primary min-h-11">Kaydet</button>
      </.form>
      <div id="skill-history" class="grid gap-2">
        <UI.spark
          :for={key <- @pack.history_fields}
          samples={@history}
          field={key}
          label={history_label(@pack, key)}
        />
      </div>
      <div id="player-card" class="rounded-2xl border border-base-300 p-3">
        <p class="text-sm font-semibold">Oyuncu kartın</p>
        <p :for={axis <- @pack.skill_axes} class="text-sm">
          {axis.label}: {Map.get((@profile && @profile.skill_ratings) || %{}, axis.id, 42)}
        </p>
      </div>
    </div>
    """
  end

  defp idols_panel(assigns) do
    ~H"""
    <div id="skill-idols" class="grid gap-3">
      <div id="idol-grid" class="idol-grid">
        <UI.idol_card
          :for={idol <- @pack.idols}
          idol={idol}
          selected?={@card.profile && @card.profile.idol_id == idol.id}
        />
      </div>
      <div :if={@card.idol} id="idol-compare" class="rounded-2xl border border-base-300 p-3">
        <p class="font-semibold">{@card.idol.name}</p>
        <p id="idol-proximity" class="text-sm">Yakınlık: %{@card.proximity}</p>
        <p :for={axis <- @pack.skill_axes} class="text-sm">
          {axis.label}: {Map.get(@card.ratings, axis.id)} / {Map.get(@card.idol.ratings, axis.id)}
        </p>
      </div>
    </div>
    """
  end

  defp league_panel(assigns) do
    ~H"""
    <div id="idol-league" class="grid gap-2">
      <p class="text-sm opacity-70">Yalnızca anonim toplamlar. İsim ve video yok.</p>
      <article :for={row <- @league} id={"league-#{row.idol_id}"} class="skill-note-row">
        <strong>{row.name}</strong>
        <span>{row.athlete_count} sporcu · {row.weekly_minutes} dk · {row.weekly_points} puan</span>
      </article>
      <div :if={@challenge} id="weekly-challenge" class="rounded-2xl border border-base-300 p-3">
        <p class="text-sm font-semibold">Haftanın Hareketi</p>
        <.link navigate={~p"/admin/notingen/gelisim/hareket/#{@challenge.id}"}>
          {@challenge.title}
        </.link>
      </div>
    </div>
    """
  end

  defp workout_panel(assigns) do
    ~H"""
    <div id="skill-workout" class="grid gap-3">
      <div id="workout-envs" class="flex flex-wrap gap-2">
        <button
          :for={env <- @pack.environments}
          id={"env-#{env.id}"}
          type="button"
          phx-click="set_env"
          phx-value-id={env.id}
          class={["btn min-h-11", @env == env.id && "btn-primary"]}
        >
          {env.label}
        </button>
      </div>
      <div id="workout-durations" class="flex flex-wrap gap-2">
        <button
          :for={min <- @pack.durations}
          id={"dur-#{min}"}
          type="button"
          phx-click="set_duration"
          phx-value-min={min}
          class={["btn min-h-11", @duration == min && "btn-primary"]}
        >
          {min} dk
        </button>
      </div>
      <button
        id="workout-generate"
        type="button"
        class="btn btn-primary min-h-11"
        phx-click="generate"
      >
        Seansı üret
      </button>
      <div :if={@session} id="workout-session" class="grid gap-2">
        <article
          :for={block <- @session.blocks}
          id={"session-#{block.kind}"}
          class="rounded-2xl border border-base-300 p-3"
        >
          <p class="font-semibold">{block.title}</p>
          <p :for={item <- block.items} class="text-sm">
            {item.title} · {item[:minutes] || item["minutes"]} dk · {item[:target] || item[:detail]}
          </p>
        </article>
        <button
          id="workout-complete"
          type="button"
          class="btn btn-primary min-h-11"
          phx-click="complete_session"
        >
          Bitti, nota yaz
        </button>
      </div>
    </div>
    """
  end

  defp library_panel(assigns) do
    ~H"""
    <div id="skill-library" class="grid gap-2">
      <.link
        :for={move <- @pack.moves}
        id={"library-#{move.id}"}
        navigate={~p"/admin/notingen/gelisim/hareket/#{move.id}"}
        class="skill-library-card"
      >
        <img
          :if={UI.move_cover_src(move.id, @pack.id)}
          class="skill-library-thumb object-cover"
          src={UI.move_cover_src(move.id, @pack.id)}
          alt=""
          width="160"
          height="90"
          decoding="async"
        />
        <span>{move.title}</span>
      </.link>
    </div>
    """
  end

  defp log_panel(assigns) do
    ~H"""
    <div id="skill-log" class="grid gap-3">
      <.form
        for={@form}
        id="skill-log-form"
        phx-submit="quick_log"
        phx-change="validate"
        class="grid gap-1"
      >
        <.input
          field={@form[:focus]}
          type="select"
          label="Odak"
          options={Enum.map(@pack.focus_areas, &{&1.label, &1.id})}
        />
        <.input field={@form[:duration_min]} type="number" label="Dakika" />
        <.input field={@form[:energy]} type="number" label="Enerji 1-5" />
        <.input field={@form[:note]} type="text" label="1 satır not" />
        <label id="skill-log-capture" class="btn min-h-11">
          Foto / kısa video ekle <.live_file_input upload={@uploads.capture} class="sr-only" />
        </label>
        <button id="skill-log-save" type="submit" class="btn btn-primary min-h-11">Nota yaz</button>
      </.form>
    </div>
    """
  end

  defp review_panel(assigns) do
    ~H"""
    <div id="skill-review" class="grid gap-2">
      <p class="font-semibold">Onay Bekleyenler / Videolar</p>
      <p :if={@reviews == []} id="review-empty" class="text-sm opacity-70">Bekleyen gönderim yok.</p>
      <UI.review_card :for={attempt <- @reviews} attempt={attempt} pack={@pack} />
      <div :if={@recent_reviews != []} id="review-recent" class="grid gap-2">
        <p class="text-sm font-semibold">Sonuçlar</p>
        <UI.review_card :for={attempt <- @recent_reviews} attempt={attempt} pack={@pack} />
      </div>
    </div>
    """
  end

  defp challenge_panel(assigns) do
    ~H"""
    <div id="skill-challenge" class="grid gap-2">
      <p class="font-semibold">Haftanın Hareketi</p>
      <.link
        :if={@challenge}
        id="challenge-open"
        navigate={~p"/admin/notingen/gelisim/hareket/#{@challenge.id}"}
        class="btn btn-primary min-h-11"
      >
        {@challenge.title}
      </.link>
    </div>
    """
  end

  defp move_panel(assigns) do
    yt =
      SkillPath.youtube_embed(
        (assigns.custom_media && assigns.custom_media.youtube_url) || assigns.move.youtube_id
      )

    watch =
      SkillPath.youtube_watch(
        assigns.move,
        assigns.custom_media && assigns.custom_media.youtube_url
      )

    assigns = assign(assigns, yt: yt, watch: watch)

    ~H"""
    <article id={"move-card-#{@move.id}"} class="grid gap-3">
      <UI.diagram move={@move} pack={@pack} />
      <ol id="move-steps" class="list-decimal pl-5 text-sm">
        <li :for={step <- @move.steps}>{step}</li>
      </ol>
      <p id="move-tip" class="text-sm opacity-80">{@move.tip}</p>
      <p class="text-sm">Hedef: {@move.target}</p>
      <div id="move-youtube" class="grid gap-2">
        <UI.youtube_preview :if={@yt} move={@move} youtube_id={@yt} watch={@watch} pack={@pack} />
        <iframe
          :if={@yt}
          id="move-youtube-embed"
          class="aspect-video w-full rounded-xl"
          src={"https://www.youtube-nocookie.com/embed/#{@yt}"}
          title={@move.title}
          allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
          allowfullscreen
        >
        </iframe>
        <a
          id="move-youtube-fallback"
          href={@watch}
          target="_blank"
          rel="noopener"
          class="btn min-h-11"
        >
          YouTube’da aç
        </a>
      </div>
      <.form
        for={to_form(%{"youtube_url" => ""}, as: :media)}
        id="move-youtube-form"
        phx-submit="save_youtube"
      >
        <.input name="media[youtube_url]" value="" label="Kendi YouTube linkin" />
        <button id="move-youtube-save" type="submit" class="btn min-h-11">Linki kaydet</button>
      </.form>
      <button
        id="move-practice"
        type="button"
        class="btn btn-primary min-h-11"
        phx-click="practice_move"
        phx-value-id={@move.id}
      >
        Pratik yaptım, nota yaz
      </button>
      <UI.submission_form
        uploads={@uploads}
        attempt_url={@attempt_url}
        attempt_nonce={@attempt_nonce}
        node_id={@move.id}
        form_id="move-attempt-form"
      />
    </article>
    """
  end

  defp history_label(pack, key) do
    field = Enum.find(pack.profile_fields, &(&1.id == key))
    (field && field.label) || key
  end

  defp profile_ready?(nil, _pack), do: false

  defp profile_ready?(_profile, %{id: "fitness"}), do: true

  defp profile_ready?(profile, _pack) do
    fields = profile.fields || %{}
    fields["birth_year"] not in [nil, ""] and fields["height_cm"] not in [nil, ""]
  end

  defp pack_id(socket), do: socket.assigns.pack.id

  defp nutrition_activity(socket) do
    snapshot = socket.assigns[:nutrition] || %{}
    snapshot[:activity_slug] || socket.assigns.pack.id
  end

  defp default_env(%{environments: [%{id: id} | _]}), do: id
  defp default_env(_), do: "home"

  defp default_focus(%{id: "fitness"}), do: "itis"
  defp default_focus(_), do: "pas"
end
