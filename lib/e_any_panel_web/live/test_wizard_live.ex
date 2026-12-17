defmodule EAnyPanelWeb.TestWizardLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.TestWizards

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Deneme sihirbazı",
       wizard: nil,
       step: nil,
       progress: nil,
       note: "",
       wizards: TestWizards.list_wizards()
     )}
  end

  def handle_params(params, _uri, socket) do
    version = params["version"]
    step_id = params["step_id"]

    wizard =
      if is_binary(version) do
        TestWizards.get_wizard(version)
      else
        TestWizards.current_wizard()
      end

    socket =
      if wizard do
        progress = TestWizards.progress(socket.assigns.current_user.id, wizard)
        step = if step_id, do: TestWizards.get_step(wizard, step_id), else: nil

        title =
          if step do
            step.title
          else
            "Deneme · #{wizard.title}"
          end

        assign(socket,
          wizard: wizard,
          progress: progress,
          step: step,
          note: "",
          page_title: title
        )
      else
        assign(socket, wizard: nil, progress: nil, step: nil, page_title: "Deneme sihirbazı")
      end

    {:noreply, socket}
  end

  def handle_event("start", _, socket) do
    wizard = socket.assigns.wizard || TestWizards.current_wizard()

    case TestWizards.next_pending_step(socket.assigns.current_user.id, wizard) do
      nil ->
        first = List.first(wizard.steps)

        {:noreply,
         push_patch(socket, to: ~p"/admin/notingen/deneme/#{wizard.version}/#{first.id}")}

      step ->
        {:noreply,
         push_patch(socket, to: ~p"/admin/notingen/deneme/#{wizard.version}/#{step.id}")}
    end
  end

  def handle_event("open_step", %{"id" => id}, socket) do
    w = socket.assigns.wizard
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/deneme/#{w.version}/#{id}")}
  end

  def handle_event("note", %{"note" => note}, socket) do
    {:noreply, assign(socket, note: note)}
  end

  def handle_event("pass", _, socket), do: save_and_advance(socket, "pass")
  def handle_event("fail", _, socket), do: save_and_advance(socket, "fail")

  def handle_event("back_home", _, socket) do
    w = socket.assigns.wizard
    {:noreply, push_patch(socket, to: ~p"/admin/notingen/deneme/#{w.version}")}
  end

  defp save_and_advance(socket, outcome) do
    user_id = socket.assigns.current_user.id
    wizard = socket.assigns.wizard
    step = socket.assigns.step

    TestWizards.save_result!(user_id, wizard.version, step.id, outcome, socket.assigns.note)
    progress = TestWizards.progress(user_id, wizard)

    next =
      wizard.steps
      |> Enum.drop_while(&(&1.id != step.id))
      |> Enum.drop(1)
      |> Enum.find(fn s ->
        case Map.get(progress.results, s.id) do
          %{outcome: o} when o in ~w(pass fail) -> false
          _ -> true
        end
      end)

    socket = assign(socket, progress: progress, note: "")

    if next do
      {:noreply,
       socket
       |> put_flash(:info, outcome_flash(outcome))
       |> push_patch(to: ~p"/admin/notingen/deneme/#{wizard.version}/#{next.id}")}
    else
      {:noreply,
       socket
       |> put_flash(:info, "Sihirbaz tamamlandı. Teşekkürler!")
       |> push_patch(to: ~p"/admin/notingen/deneme/#{wizard.version}")}
    end
  end

  defp outcome_flash("pass"), do: "Kaydedildi: Oldu ✅"
  defp outcome_flash("fail"), do: "Kaydedildi: Olmadı ❌"
  defp outcome_flash(_), do: "Kaydedildi"

  def render(assigns) do
    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="wizard"
      title={@page_title}
      show_fab={false}
    >
      <%= cond do %>
        <% is_nil(@wizard) -> %>
          <section id="wizard-empty" class="grid gap-3">
            <p class="text-sm opacity-70">Henüz deneme sihirbazı yok.</p>
          </section>
        <% @step -> %>
          <.step_screen wizard={@wizard} step={@step} progress={@progress} note={@note} />
        <% true -> %>
          <.home_screen wizard={@wizard} progress={@progress} />
      <% end %>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  attr :wizard, :map, required: true
  attr :progress, :map, required: true

  defp home_screen(assigns) do
    assigns =
      assign(assigns,
        result_rows:
          Enum.map(assigns.wizard.steps, fn s ->
            {s, Map.get(assigns.progress.results, s.id)}
          end)
      )

    ~H"""
    <section id="wizard-home" class="grid gap-4">
      <div id="wizard-intro" class="rounded-2xl border border-primary/30 bg-primary/5 p-4">
        <p class="text-sm font-semibold text-primary">Deneme sihirbazı</p>
        <h2 class="mt-1 text-xl font-bold">{@wizard.title}</h2>
        <p class="mt-2 text-sm opacity-80">{@wizard.summary}</p>
        <p class="mt-2 text-xs opacity-60">
          Sürüm {@wizard.version} · {@progress.answered}/{@progress.total} adım
        </p>
        <button
          id="wizard-start"
          type="button"
          class="btn btn-primary mt-4 min-h-11 w-full"
          phx-click="start"
        >
          {if @progress.answered == 0, do: "Başla (#{@progress.total} adım)", else: "Devam et"}
        </button>
        <.link navigate={~p"/admin/notingen"} class="btn btn-ghost mt-2 min-h-11 w-full">
          Notlara dön
        </.link>
      </div>

      <section id="wizard-results" class="grid gap-2">
        <h3 class="font-semibold">Deneme sonuçları</h3>
        <p :if={@progress.failed > 0} id="wizard-failed-count" class="text-sm text-error">
          {@progress.failed} adım «Olmadı» — notla birlikte tekrar deneyin.
        </p>
        <article
          :for={{step, result} <- @result_rows}
          id={"wizard-result-#{step.id}"}
          class="rounded-xl border border-base-300 bg-base-100 p-3"
        >
          <div class="flex items-start justify-between gap-2">
            <div class="min-w-0">
              <p class="font-medium">{step.title}</p>
              <p class="text-xs opacity-60">{outcome_label(result)}</p>
              <p :if={result && result.note != ""} class="mt-1 text-sm opacity-80">{result.note}</p>
            </div>
            <button
              type="button"
              class="btn btn-ghost btn-sm min-h-11 shrink-0"
              phx-click="open_step"
              phx-value-id={step.id}
            >
              Aç
            </button>
          </div>
        </article>
      </section>
    </section>
    """
  end

  attr :wizard, :map, required: true
  attr :step, :map, required: true
  attr :progress, :map, required: true
  attr :note, :string, required: true

  defp step_screen(assigns) do
    idx = Enum.find_index(assigns.wizard.steps, &(&1.id == assigns.step.id)) || 0
    assigns = assign(assigns, step_index: idx + 1, step_total: length(assigns.wizard.steps))

    ~H"""
    <section id="wizard-step" class="grid gap-4">
      <div class="flex items-center justify-between gap-2">
        <button
          id="wizard-step-back"
          type="button"
          class="btn btn-ghost btn-sm min-h-11"
          phx-click="back_home"
        >
          Liste
        </button>
        <p id="wizard-step-progress" class="text-xs opacity-60">
          {@step_index} / {@step_total}
        </p>
      </div>

      <div class="rounded-2xl border border-base-300 bg-base-100 p-4">
        <h2 id="wizard-step-title" class="text-xl font-bold">{@step.title}</h2>
        <p class="mt-3 text-sm opacity-80">
          <span class="font-semibold">Ne denenecek:</span> {@step.what}
        </p>
        <p class="mt-3 text-sm opacity-80">
          <span class="font-semibold">Beklenen:</span> {@step.expect}
        </p>
        <p :if={@step.safe_note != ""} class="mt-3 rounded-lg bg-warning/10 p-2 text-xs">
          Güvenli deneme: {@step.safe_note}
        </p>

        <.link
          id="wizard-open-target"
          navigate={@step.path}
          class="btn btn-outline mt-4 min-h-11 w-full"
        >
          Bu ekranı aç
        </.link>
      </div>

      <form id="wizard-note-form" phx-change="note" class="grid gap-2">
        <label class="text-sm font-medium" for="wizard-note">Not (isteğe bağlı)</label>
        <textarea
          id="wizard-note"
          name="note"
          rows="3"
          class="textarea textarea-bordered w-full"
          placeholder="Olmadıysa kısaca ne gördünüz?"
        >{@note}</textarea>
      </form>

      <div class="grid grid-cols-2 gap-3">
        <button id="wizard-pass" type="button" class="btn btn-primary min-h-12" phx-click="pass">
          Oldu ✅
        </button>
        <button
          id="wizard-fail"
          type="button"
          class="btn btn-outline btn-error min-h-12"
          phx-click="fail"
        >
          Olmadı ❌
        </button>
      </div>
    </section>
    """
  end

  defp outcome_label(nil), do: "Bekliyor"
  defp outcome_label(%{outcome: "pass"}), do: "Oldu ✅"
  defp outcome_label(%{outcome: "fail"}), do: "Olmadı ❌"
  defp outcome_label(%{outcome: "pending"}), do: "Bekliyor"
  defp outcome_label(_), do: "Bekliyor"
end
