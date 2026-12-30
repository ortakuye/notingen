defmodule EAnyPanelWeb.SkillPathComponents do
  @moduledoc "Note-simple Gelişim Yolu pieces: HUD, path nodes, idol cards, diagrams."
  use Phoenix.Component
  use EAnyPanelWeb, :verified_routes

  attr :card, :map, required: true

  def hud(assigns) do
    pack = assigns.card[:pack]
    football? = is_nil(pack) or pack.id == "football"
    nutrition? = pack && EAnyPanel.SkillPath.nutrition_available?(pack.id)
    assigns = assign(assigns, football?: football?, nutrition?: nutrition?)

    ~H"""
    <div id="skill-hud" class="skill-hud">
      <div id="skill-streak" class="skill-hud-chip">
        <span class="skill-hud-k">Seri</span>
        <strong>{@card.streak}</strong>
      </div>
      <div id="skill-xp" class="skill-hud-chip">
        <span class="skill-hud-k">XP</span>
        <strong>{@card.xp}</strong>
      </div>
      <div id="skill-level" class="skill-hud-chip">
        <span class="skill-hud-k">Seviye</span>
        <strong>{@card.level}</strong>
      </div>
      <.link
        :if={@nutrition?}
        id="skill-open-nutrition"
        navigate={~p"/admin/notingen/gelisim/beslenme"}
        class="skill-hud-chip"
      >
        Beslenme
      </.link>
      <.link
        :if={@football?}
        id="skill-idol-badge"
        navigate={~p"/admin/notingen/gelisim/idoller"}
        class="skill-hud-chip skill-idol-chip"
      >
        <span class="skill-hud-k">İdol</span>
        <strong>{(@card.idol && @card.idol.initials) || "+"}</strong>
      </.link>
      <.link
        id="skill-open-workout"
        navigate={~p"/admin/notingen/gelisim/antrenman"}
        class="skill-hud-chip"
      >
        Antrenman
      </.link>
      <.link
        id="skill-open-coach"
        navigate={~p"/admin/notingen/gelisim/antrenor"}
        class="skill-hud-chip"
      >
        Antrenör
      </.link>
      <.link
        :if={@football?}
        id="skill-open-league"
        navigate={~p"/admin/notingen/gelisim/lig"}
        class="skill-hud-chip"
      >
        Lig
      </.link>
    </div>
    """
  end

  attr :units, :list, required: true
  attr :pack, :map, default: nil

  def path(assigns) do
    pack_id = (assigns.pack && assigns.pack.id) || "football"

    units =
      Enum.map(assigns.units, fn unit ->
        unit
        |> Map.put(:cover, unit_cover_src(unit.id, pack_id))
        |> Map.put(:stats, path_stats([unit]))
      end)

    stats = path_stats(assigns.units)
    assigns = assign(assigns, stats: stats, units: units)

    ~H"""
    <div id="skill-path" class="skill-path">
      <header id="skill-path-hero" class="skill-path-hero">
        <div class="skill-path-hero-copy">
          <p class="skill-path-kicker">{(@pack && @pack.label) || "Gelişim"}</p>
          <h1 class="skill-path-heading">Gelişim Yolu</h1>
          <p id="skill-path-progress-label" class="skill-path-progress-label">
            {@stats.done} / {@stats.total} hareket
          </p>
        </div>
        <div
          id="skill-path-progress"
          class="skill-progress"
          role="progressbar"
          aria-valuemin="0"
          aria-valuemax={@stats.total}
          aria-valuenow={@stats.done}
        >
          <div class="skill-progress-bar" style={"width: #{@stats.pct}%"}></div>
        </div>
      </header>

      <section :for={unit <- @units} id={"skill-unit-#{unit.id}"} class="skill-unit">
        <div class="skill-unit-cover">
          <img
            :if={unit.cover}
            id={"skill-unit-cover-#{unit.id}"}
            class="skill-unit-cover-img object-cover"
            src={unit.cover}
            alt={unit.title}
            width="1280"
            height="720"
            decoding="async"
          />
          <div class="skill-unit-cover-copy">
            <h2 class="skill-unit-title">{unit.title}</h2>
            <p class="skill-unit-meta">{unit.stats.done} / {unit.stats.total}</p>
          </div>
        </div>
        <ol class="skill-nodes">
          <li
            :for={{node, idx} <- Enum.with_index(unit.nodes)}
            id={"skill-node-#{node.id}"}
            class={["skill-node", "is-#{node.state}", rem(idx, 2) == 1 && "is-offset"]}
          >
            <.link
              id={"skill-node-link-#{node.id}"}
              navigate={~p"/admin/notingen/gelisim/hareket/#{node[:move_id] || node.id}"}
              class="skill-node-btn"
            >
              <span class="skill-node-mark">{node_mark(node)}</span>
              <span class="skill-node-label">{node.title}</span>
            </.link>
          </li>
        </ol>
      </section>
    </div>
    """
  end

  attr :idol, :map, required: true
  attr :selected?, :boolean, default: false

  def idol_card(assigns) do
    ~H"""
    <button
      type="button"
      id={"idol-card-#{@idol.id}"}
      phx-click="choose_idol"
      phx-value-id={@idol.id}
      class={["idol-card", @selected? && "is-selected"]}
      style={"--idol: #{@idol.color}; --idol-accent: #{@idol.accent}"}
    >
      <svg viewBox="0 0 160 210" class="idol-svg" aria-hidden="true">
        <rect x="6" y="6" width="148" height="198" rx="18" fill={@idol.color} />
        <rect x="16" y="16" width="128" height="178" rx="14" fill={@idol.accent} opacity="0.18" />
        <circle cx="80" cy="78" r="34" fill={@idol.accent} />
        <text x="80" y="86" text-anchor="middle" font-size="22" font-weight="700" fill={@idol.color}>
          {@idol.initials}
        </text>
        <text x="80" y="140" text-anchor="middle" font-size="13" font-weight="700" fill="#fff">
          {@idol.name}
        </text>
        <text x="80" y="160" text-anchor="middle" font-size="10" fill="#fff" opacity="0.85">
          {@idol.role}
        </text>
      </svg>
    </button>
    """
  end

  attr :move, :map, required: true

  attr :pack, :map, default: nil

  def diagram(assigns) do
    pack_id = (assigns.pack && assigns.pack.id) || "football"
    cover = move_cover_src(assigns.move.id, pack_id)
    assigns = assign(assigns, :cover, cover)

    ~H"""
    <figure id={"move-diagram-#{@move.id}"} class="move-diagram-card">
      <img
        :if={@cover}
        class="move-diagram object-cover"
        src={@cover}
        alt={"#{@move.title} hareket şeması"}
        width="1280"
        height="720"
        decoding="async"
      />
      <svg :if={!@cover} viewBox="0 0 320 180" class="move-diagram" role="img">
        <rect width="320" height="180" rx="16" fill="#0f241c" />
        <rect
          x="16"
          y="16"
          width="288"
          height="148"
          rx="12"
          fill="#163328"
          stroke="#c8f542"
          stroke-width="2"
        />
        <circle cx="70" cy="90" r="10" fill="#f4d35e" />
        <circle cx="160" cy="70" r="8" fill="#e8f5ef" />
        <circle cx="240" cy="110" r="8" fill="#e8f5ef" />
        <path d="M80 90 C120 90, 130 70, 160 70" stroke="#c8f542" stroke-width="3" fill="none" />
        <path d="M168 74 C200 90, 210 110, 232 110" stroke="#d4a27f" stroke-width="3" fill="none" />
        <text x="160" y="150" text-anchor="middle" fill="#e8f5ef" font-size="12">{@move.title}</text>
      </svg>
      <figcaption class="move-diagram-caption">{@move.title}</figcaption>
    </figure>
    """
  end

  attr :move, :map, required: true
  attr :youtube_id, :string, default: nil
  attr :watch, :string, required: true

  attr :pack, :map, default: nil

  def youtube_preview(assigns) do
    pack_id = (assigns[:pack] && assigns.pack.id) || "football"
    cover = move_cover_src(assigns.move.id, pack_id) || "/images/logo.svg"
    thumb = youtube_thumb_src(assigns.youtube_id) || cover
    assigns = assign(assigns, cover: cover, thumb: thumb)

    ~H"""
    <a
      id="move-youtube-preview"
      class="move-yt-card"
      href={@watch}
      target="_blank"
      rel="noopener"
    >
      <img
        id="move-youtube-thumb"
        class="move-yt-thumb object-cover"
        src={@thumb}
        alt={"#{@move.title} videosu"}
        width="1280"
        height="720"
        decoding="async"
        data-fallback={@cover}
        phx-hook="YtThumb"
        onerror="this.onerror=null;this.src=this.dataset.fallback"
      />
      <span class="move-yt-play" aria-hidden="true">
        <span class="move-yt-play-btn">▶</span>
      </span>
      <span class="move-yt-label">Videoyu izle</span>
    </a>
    """
  end

  def unit_cover_src(unit_id, pack_id \\ "football"), do: static_cover(pack_id, "units", unit_id)
  def move_cover_src(move_id, pack_id \\ "football"), do: static_cover(pack_id, "moves", move_id)

  def youtube_thumb_src(id) when is_binary(id) and id != "" do
    "https://img.youtube.com/vi/#{id}/hqdefault.jpg"
  end

  def youtube_thumb_src(_), do: nil

  attr :samples, :list, required: true
  attr :field, :string, required: true
  attr :label, :string, required: true

  def spark(assigns) do
    values =
      assigns.samples
      |> Enum.map(fn s -> Map.get(s.metrics || %{}, assigns.field) end)
      |> Enum.filter(&is_number/1)

    assigns = assign(assigns, :values, values)

    ~H"""
    <div id={"skill-chart-#{@field}"} class="skill-chart">
      <p class="text-xs opacity-70">{@label}</p>
      <p :if={@values != []} class="text-sm font-semibold">{List.last(@values)}</p>
      <svg :if={@values != []} viewBox="0 0 200 48" class="skill-spark">
        <polyline
          :if={length(@values) > 1}
          fill="none"
          stroke="#c8f542"
          stroke-width="2"
          points={spark_points(@values)}
        />
        <circle
          :if={length(@values) == 1}
          cx="16"
          cy="24"
          r="4"
          fill="#c8f542"
        />
      </svg>
      <p :if={@values == []} class="text-xs opacity-50">Henüz kayıt yok</p>
    </div>
    """
  end

  defp path_stats(units) do
    nodes = Enum.flat_map(units, &(&1.nodes || []))
    total = length(nodes)

    done =
      Enum.count(nodes, fn node ->
        node.state in ["completed", "mastered"]
      end)

    pct = if total == 0, do: 0, else: round(done / total * 100)
    %{done: done, total: total, pct: pct}
  end

  defp static_cover(pack_id, kind, id) when is_binary(id) do
    folder = EAnyPanel.SkillPath.Packs.cover_folder(pack_id)

    Enum.find_value([".svg", ".jpg", ".png", ".webp"], fn ext ->
      rel = "images/gelisim/#{folder}/#{kind}/#{id}#{ext}"

      case :code.priv_dir(:e_any_panel) do
        priv when is_list(priv) or is_binary(priv) ->
          path = Path.join([to_string(priv), "static", rel])
          if File.regular?(path), do: "/" <> rel, else: nil

        _ ->
          nil
      end
    end)
  end

  defp static_cover(_, _, _), do: nil

  attr :paths, :list, required: true
  attr :active_id, :string, required: true
  attr :kicker, :string, default: "İdol yolu"
  attr :picker_id, :string, default: "idol-path-picker"

  def idol_path_picker(assigns) do
    ~H"""
    <div id={@picker_id} class="idol-path-picker">
      <p class="skill-path-kicker">{@kicker}</p>
      <div class="idol-path-choices">
        <button
          :for={path <- @paths}
          type="button"
          id={"idol-path-#{path.id}"}
          phx-click="choose_idol_path"
          phx-value-id={path.id}
          class={["idol-path-btn", @active_id == path.id && "is-selected"]}
        >
          <strong>{path.title}</strong>
          <span>{path.slogan}</span>
        </button>
      </div>
    </div>
    """
  end

  attr :packs, :list, required: true
  attr :active_id, :string, required: true

  def track_picker(assigns) do
    ~H"""
    <div id="skill-track-picker" class="idol-path-picker">
      <p class="skill-path-kicker">Gelişim yolu</p>
      <div class="skill-track-choices">
        <button
          :for={pack <- @packs}
          type="button"
          id={"skill-track-#{pack.id}"}
          phx-click="choose_pack"
          phx-value-id={pack.id}
          class={["idol-path-btn", @active_id == pack.id && "is-selected"]}
        >
          <strong>{pack.label}</strong>
          <span>{track_slogan(pack)}</span>
        </button>
      </div>
    </div>
    """
  end

  attr :task, :map, required: true
  attr :struggle_help, :string, default: nil
  attr :pack, :map, default: nil

  def today_hero(assigns) do
    step = assigns.task.step
    move_id = step && (step[:move_id] || step.move_id)
    pack_id = (assigns.pack && assigns.pack.id) || "football"
    cover = move_id && move_cover_src(move_id, pack_id)
    note_tag = assigns.task[:note_tag] || (assigns.pack && assigns.pack.label) || "Futbol"
    target_label = assigns.task[:target_label]

    assigns =
      assign(assigns,
        step: step,
        move_id: move_id,
        cover: cover,
        note_tag: note_tag,
        target_label: target_label
      )

    ~H"""
    <article :if={@step} id="today-task" class={["today-hero", @task.due? && "is-due"]}>
      <p class="skill-path-kicker">Bugünün 5 dakikalık görevi</p>
      <h2 id="today-task-title" class="today-hero-title">{@step.title}</h2>
      <p id="today-task-meta" class="today-hero-meta">
        {@step.minutes} dk · {@step.reps} tekrar
      </p>
      <p :if={@target_label} id="today-task-target" class="today-hero-target">{@target_label}</p>
      <img
        :if={@cover}
        id="today-task-visual"
        class="today-hero-visual object-cover"
        src={@cover}
        alt={@step.title}
        width="1280"
        height="720"
        decoding="async"
      />
      <p id="today-task-tip" class="today-hero-tip">{@step.tip}</p>
      <p id="today-task-stars" class="today-hero-stars" aria-label={"#{@task.stars} yıldız"}>
        {star_marks(@task.stars)}
      </p>
      <p :if={@task.nudge} id="today-task-nudge" class="today-hero-nudge">{@task.nudge}</p>
      <p :if={@struggle_help} id="today-task-easier" class="today-hero-easier">{@struggle_help}</p>
      <form id="today-task-form" phx-submit="hero_action" class="today-hero-form">
        <input type="hidden" name="node_id" value={@step.id} />
        <input
          id="today-task-note"
          type="text"
          name="note"
          class="skill-quick-input"
          placeholder="1 satır antrenman notu (isteğe bağlı)"
          autocomplete="off"
        />
        <label id="today-task-save-wrap" class="today-hero-save">
          <input id="today-task-save-note" type="checkbox" name="save_note" value="true" checked />
          Notlara #{@note_tag} olarak kaydet
        </label>
        <div class="today-hero-actions">
          <button
            id="today-task-done"
            type="submit"
            name="intent"
            value="done"
            class="btn btn-primary min-h-11"
          >
            Yaptım! ⭐
          </button>
          <button
            id="today-task-struggle"
            type="submit"
            name="intent"
            value="struggle"
            class="btn min-h-11 today-hero-struggle"
          >
            Zorlandım, tekrar hatırlat
          </button>
        </div>
      </form>
      <button
        :if={@task.can_advance?}
        id="today-task-advance"
        type="button"
        class="btn min-h-11"
        phx-click="hero_advance"
        phx-value-id={@step.id}
      >
        Sonraki harekete geç
      </button>
    </article>
    """
  end

  attr :items, :list, required: true

  def reminder_queue(assigns) do
    ~H"""
    <section :if={@items != []} id="reminder-queue" class="reminder-queue">
      <h2 class="today-hero-title">Bugün Tekrar Dene / Hatırlatıcı</h2>
      <article
        :for={item <- @items}
        id={"reminder-#{item.node_id}"}
        class={["reminder-card", item.due? && "is-due"]}
      >
        <p class="font-semibold">{item.title}</p>
        <p :if={item.due?} id={"reminder-nudge-#{item.node_id}"} class="today-hero-nudge">
          Bu harekette biraz takılmıştık — bugün kolay adımla 3 dakika tekrar deneyelim!
        </p>
        <p class="today-hero-easier">{item.easier}</p>
        <div class="reminder-cadence" id={"reminder-cadence-#{item.node_id}"}>
          <button
            type="button"
            id={"reminder-#{item.node_id}-1"}
            class={["btn min-h-11", item.reminder_interval_days == 1 && "btn-primary"]}
            phx-click="set_reminder"
            phx-value-id={item.node_id}
            phx-value-days="1"
          >
            Yarın
          </button>
          <button
            type="button"
            id={"reminder-#{item.node_id}-2"}
            class={["btn min-h-11", item.reminder_interval_days == 2 && "btn-primary"]}
            phx-click="set_reminder"
            phx-value-id={item.node_id}
            phx-value-days="2"
          >
            2 gün sonra
          </button>
          <button
            type="button"
            id={"reminder-#{item.node_id}-3"}
            class={["btn min-h-11", item.reminder_interval_days == 3 && "btn-primary"]}
            phx-click="set_reminder"
            phx-value-id={item.node_id}
            phx-value-days="3"
          >
            3 gün sonra
          </button>
        </div>
      </article>
    </section>
    """
  end

  attr :done?, :boolean, default: false
  attr :message, :string, default: nil

  def weak_foot_spark(assigns) do
    ~H"""
    <div id="weak-foot-spark" class="weak-foot-spark">
      <button
        id="weak-foot-checkin"
        type="button"
        class="btn min-h-11"
        phx-click="weak_foot"
      >
        Zayıf ayakla 10 dokunuş yaptım
      </button>
      <p :if={@done? or @message} id="weak-foot-copy" class="today-hero-tip">
        {@message || "Kaldığın yerden devam!"}
      </p>
    </div>
    """
  end

  attr :uploads, :any, required: true
  attr :attempt_url, :string, default: ""
  attr :attempt_nonce, :integer, default: 0
  attr :node_id, :string, default: nil
  attr :form_id, :string, default: "move-attempt-form"

  def submission_form(assigns) do
    ~H"""
    <form
      id={@form_id}
      phx-submit="submit_attempt"
      phx-change="validate"
      class="activity-submit grid gap-2"
    >
      <input :if={@node_id} type="hidden" name="attempt[node_id]" value={@node_id} />
      <p class="text-sm font-semibold">Hareketi Gönder / Video Yükle</p>
      <label id={"#{@form_id}-capture"} class="btn btn-primary min-h-11">
        Kamera veya galeri
        <.live_file_input upload={@uploads.submission} class="sr-only" accept="video/*,image/*" />
      </label>
      <p class="text-xs opacity-70">Video veya fotoğraf. İstersen YouTube linki de yapıştır.</p>
      <input
        id={"#{@form_id}-url-#{@attempt_nonce}"}
        type="url"
        name="attempt[youtube_url]"
        value={@attempt_url}
        class="input"
        placeholder="YouTube veya Shorts linki (isteğe bağlı)"
      />
      <input
        id={"#{@form_id}-note"}
        type="text"
        name="attempt[player_note]"
        class="input"
        maxlength="280"
        placeholder="1 satır not (isteğe bağlı)"
        autocomplete="off"
      />
      <button id={"#{@form_id}-send"} type="submit" class="btn btn-primary min-h-11">
        Gönder
      </button>
    </form>
    """
  end

  attr :attempt, :map, required: true

  def submission_player(assigns) do
    kind = assigns.attempt.media_kind
    rel = assigns.attempt.media_relpath
    yt = EAnyPanel.SkillPath.youtube_embed(assigns.attempt.media_url)
    photo? = kind == "upload_photo" or EAnyPanel.SkillPath.Media.photo?(rel)
    video? = kind == "upload_video" or EAnyPanel.SkillPath.Media.video?(rel)
    assigns = assign(assigns, yt: yt, photo?: photo?, video?: video?)

    ~H"""
    <div id={"submission-player-#{@attempt.id}"} class="activity-player">
      <img
        :if={@photo? and @attempt.media_relpath}
        id={"review-photo-#{@attempt.id}"}
        class="mt-2 w-full rounded-xl"
        src={~p"/admin/notingen/gelisim/medya/#{@attempt.id}"}
        alt="Gönderilen fotoğraf"
      />
      <video
        :if={@video? and @attempt.media_relpath}
        id={"review-video-#{@attempt.id}"}
        class="mt-2 w-full rounded-xl"
        controls
        playsinline
        src={~p"/admin/notingen/gelisim/medya/#{@attempt.id}"}
      >
      </video>
      <div :if={@yt} id={"review-youtube-#{@attempt.id}"} class="grid gap-2 mt-2">
        <iframe
          class="aspect-video w-full rounded-xl"
          src={"https://www.youtube-nocookie.com/embed/#{@yt}"}
          title="YouTube denemesi"
          allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture"
          allowfullscreen
        >
        </iframe>
        <a
          id={"review-youtube-link-#{@attempt.id}"}
          href={@attempt.media_url}
          target="_blank"
          rel="noopener"
          class="btn min-h-11"
        >
          YouTube’da aç
        </a>
      </div>
    </div>
    """
  end

  attr :attempt, :map, required: true
  attr :pack, :map, default: nil

  def review_card(assigns) do
    title =
      case EAnyPanel.SkillPath.Packs.find_move(assigns.attempt.drill_id) do
        {_pack, move} -> move.title
        _ -> assigns.attempt.drill_id
      end

    assigns = assign(assigns, :title, title)

    ~H"""
    <article
      id={"review-#{@attempt.id}"}
      class="rounded-2xl border border-base-300 p-3 grid gap-2"
    >
      <p class="font-semibold">{@title}</p>
      <p :if={@attempt.player_note not in [nil, ""]} class="text-sm">{@attempt.player_note}</p>
      <p :if={@attempt.status == "ai_requested"} id={"review-ai-wait-#{@attempt.id}"} class="text-sm">
        AI incelemesi bekleniyor.
      </p>
      <p
        :if={@attempt.status == "approved"}
        id={"review-badge-#{@attempt.id}"}
        class="approval-badge"
      >
        {EAnyPanel.SkillPath.ReviewerRole.badge(@attempt.reviewer_role || "veli")}
      </p>
      <p :if={@attempt.status in ["approved", "retry_needed"] and @attempt.stars} class="text-sm">
        {@attempt.stars} yıldız
      </p>
      <p
        :if={@attempt.status in ["approved", "retry_needed"] and @attempt.feedback not in [nil, ""]}
        class="text-sm"
      >
        {@attempt.feedback}
      </p>
      <.submission_player attempt={@attempt} />
      <form
        :if={@attempt.status in ["pending", "ai_requested"]}
        id={"review-form-#{@attempt.id}"}
        phx-submit="review"
        class="grid gap-2"
      >
        <input type="hidden" name="attempt_id" value={@attempt.id} />
        <fieldset id={"review-roles-#{@attempt.id}"} class="activity-roles">
          <legend class="text-sm">Kim bakıyor?</legend>
          <label
            :for={{label, role} <- EAnyPanel.SkillPath.ReviewerRole.choices()}
            id={"review-role-#{@attempt.id}-#{role}"}
            class="activity-role-choice"
          >
            <input type="radio" name="reviewer_role" value={role} checked={role == "veli"} />
            {label}
          </label>
        </fieldset>
        <fieldset id={"review-stars-#{@attempt.id}"} class="activity-stars">
          <legend class="text-sm">Yıldız</legend>
          <label :for={n <- 1..3} class="activity-star-choice">
            <input type="radio" name="stars" value={n} checked={n == 2} />
            {n} ★
          </label>
        </fieldset>
        <input
          id={"review-feedback-#{@attempt.id}"}
          type="text"
          name="feedback"
          class="input"
          maxlength="280"
          placeholder="Kısa teşvik notu"
          autocomplete="off"
        />
        <div class="flex flex-wrap gap-2">
          <button
            id={"review-approve-#{@attempt.id}"}
            type="submit"
            name="decision"
            value="approved"
            class="btn btn-primary min-h-11"
          >
            Hareketi Onayla
          </button>
          <button
            id={"review-retry-#{@attempt.id}"}
            type="submit"
            name="decision"
            value="retry_needed"
            class="btn min-h-11"
          >
            Tekrar Dene
          </button>
        </div>
      </form>
      <button
        :if={@attempt.status == "pending"}
        id={"review-ai-#{@attempt.id}"}
        type="button"
        class="btn min-h-11"
        phx-click="request_ai"
        phx-value-id={@attempt.id}
      >
        AI İncelemesi İste
      </button>
    </article>
    """
  end

  attr :reviews, :list, required: true

  def pending_strip(assigns) do
    ~H"""
    <section :if={@reviews != []} id="pending-submissions" class="pending-strip">
      <p class="font-semibold">Onay Bekleyenler / Videolar</p>
      <.link
        id="pending-submissions-open"
        navigate={~p"/admin/notingen/gelisim/inceleme"}
        class="btn min-h-11"
      >
        {length(@reviews)} gönderim bekliyor
      </.link>
    </section>
    """
  end

  attr :snapshot, :map, required: true

  def nutrition_home(assigns) do
    ~H"""
    <section id="nutrition-home" class="nutrition-card">
      <div class="nutrition-home-head">
        <div>
          <p class="skill-path-kicker">Beslenme</p>
          <p id="nutrition-home-progress" class="today-hero-tip">{@snapshot.today.message}</p>
        </div>
        <.link
          id="nutrition-open"
          navigate={~p"/admin/notingen/gelisim/beslenme"}
          class="btn min-h-11"
        >
          Tavsiyeler
        </.link>
      </div>
      <.nutrition_checks snapshot={@snapshot} />
    </section>
    """
  end

  attr :snapshot, :map, required: true
  attr :note_nonce, :integer, default: 0

  def nutrition_panel(assigns) do
    ~H"""
    <div id="nutrition-panel" class="grid gap-3">
      <p id="nutrition-activity" class="skill-path-kicker">{@snapshot.label} · Beslenme</p>
      <article id="nutrition-idol-tip" class="nutrition-card">
        <p class="skill-path-kicker">{@snapshot.idol_tip.title}</p>
        <p id="nutrition-idol-tip-body" class="today-hero-tip">{@snapshot.idol_tip.body}</p>
      </article>

      <article
        :for={cat <- @snapshot.categories}
        id={"nutrition-cat-#{cat.id}"}
        class="nutrition-card"
      >
        <p class="skill-path-kicker">{cat.when}</p>
        <h2 class="today-hero-title">{cat.title}</h2>
        <p class="today-hero-tip">{cat.tip}</p>
      </article>

      <section id="nutrition-daily" class="nutrition-card">
        <p class="skill-path-kicker">Bugünün kontrolü</p>
        <h2 class="today-hero-title">3 küçük adım</h2>
        <p id="nutrition-progress" class="today-hero-tip">{@snapshot.today.message}</p>
        <.nutrition_checks snapshot={@snapshot} />
        <form id="nutrition-note-form" phx-submit="nutrition_note" class="today-hero-form">
          <input
            id={"nutrition-note-#{@note_nonce}"}
            type="text"
            name="note"
            class="skill-quick-input"
            placeholder="1 satır beslenme notu (isteğe bağlı)"
            autocomplete="off"
          />
          <button id="nutrition-note-save" type="submit" class="btn btn-primary min-h-11">
            #{@snapshot.label} notuna yaz
          </button>
        </form>
      </section>
    </div>
    """
  end

  attr :snapshot, :map, required: true

  def nutrition_checks(assigns) do
    ~H"""
    <div id="nutrition-checks" class="nutrition-checks">
      <button
        :for={item <- @snapshot.daily_items}
        type="button"
        id={"nutrition-check-#{item.id}"}
        phx-click="nutrition_toggle"
        phx-value-id={item.id}
        class={["nutrition-check-btn", item.done? && "is-done"]}
      >
        <span class="nutrition-check-mark">{if(item.done?, do: "✓", else: "○")}</span>
        <span>{item.label}</span>
      </button>
    </div>
    """
  end

  defp track_slogan(%{id: "fitness"}), do: "1 tekrarla başla, yaptıkça artsın"
  defp track_slogan(%{id: "football"}), do: "İdol yolları ve 5 dakikalık görev"
  defp track_slogan(_), do: "Kısa günlük adım"

  defp star_marks(stars) when is_integer(stars) do
    filled = String.duplicate("★", max(stars, 0))
    empty = String.duplicate("☆", max(3 - stars, 0))
    filled <> empty
  end

  defp star_marks(_), do: "☆☆☆"

  defp node_mark(%{state: "mastered", badge: "gold"}), do: "★"
  defp node_mark(%{state: "mastered", badge: "silver"}), do: "◆"
  defp node_mark(%{state: "mastered"}), do: "●"
  defp node_mark(%{state: "completed"}), do: "✓"
  defp node_mark(%{state: "needs_practice"}), do: "↻"
  defp node_mark(%{state: "current"}), do: "►"
  defp node_mark(%{state: "locked"}), do: "·"
  defp node_mark(_), do: "○"

  defp spark_points(values) do
    min_v = Enum.min(values)
    max_v = Enum.max(values)
    span = max(max_v - min_v, 1)
    last = max(length(values) - 1, 1)

    values
    |> Enum.with_index()
    |> Enum.map(fn {v, i} ->
      x = 8 + i / last * 184
      y = 40 - (v - min_v) / span * 32
      "#{Float.round(x, 1)},#{Float.round(y, 1)}"
    end)
    |> Enum.join(" ")
  end
end
