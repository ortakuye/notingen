defmodule EAnyPanel.TestWizards do
  @moduledoc """
  Data-driven release test wizards loaded from `priv/test_wizards/*.json`.
  Per-user step outcomes live in `test_wizard_step_results`.
  """

  import Ecto.Query
  alias EAnyPanel.Repo
  alias EAnyPanel.TestWizards.StepResult

  @outcomes ~w(pending pass fail)

  def outcomes, do: @outcomes

  def dir do
    case :code.priv_dir(:e_any_panel) do
      path when is_list(path) -> Path.join(List.to_string(path), "test_wizards")
      _ -> Path.expand("priv/test_wizards", File.cwd!())
    end
  end

  def list_wizards do
    dir()
    |> Path.join("*.json")
    |> Path.wildcard()
    |> Enum.map(&load_file!/1)
    |> Enum.sort_by(&{&1.released_at, &1.version}, :desc)
  end

  def current_wizard do
    case list_wizards() do
      [wiz | _] -> wiz
      [] -> nil
    end
  end

  def get_wizard(version) when is_binary(version) do
    Enum.find(list_wizards(), &(&1.version == version))
  end

  def get_step(wizard, step_id) when is_map(wizard) do
    Enum.find(wizard.steps, &(&1.id == step_id))
  end

  def results_for(user_id, version) do
    Repo.all(
      from r in StepResult,
        where: r.user_id == ^user_id and r.wizard_version == ^version,
        order_by: [asc: r.step_id]
    )
  end

  def results_map(user_id, version) do
    Map.new(results_for(user_id, version), &{&1.step_id, &1})
  end

  def progress(user_id, wizard) when is_map(wizard) do
    results = results_map(user_id, wizard.version)
    total = length(wizard.steps)

    answered =
      Enum.count(wizard.steps, fn step ->
        case Map.get(results, step.id) do
          %{outcome: o} when o in ~w(pass fail) -> true
          _ -> false
        end
      end)

    failed =
      Enum.count(wizard.steps, fn step ->
        match?(%{outcome: "fail"}, Map.get(results, step.id))
      end)

    %{
      total: total,
      answered: answered,
      remaining: max(total - answered, 0),
      failed: failed,
      complete?: answered >= total and total > 0,
      results: results
    }
  end

  def next_pending_step(user_id, wizard) do
    results = results_map(user_id, wizard.version)

    Enum.find(wizard.steps, fn step ->
      case Map.get(results, step.id) do
        %{outcome: o} when o in ~w(pass fail) -> false
        _ -> true
      end
    end)
  end

  def save_result!(user_id, version, step_id, outcome, note \\ "")
      when outcome in ~w(pass fail) do
    attrs = %{
      user_id: user_id,
      wizard_version: version,
      step_id: step_id,
      outcome: outcome,
      note: note |> to_string() |> String.trim() |> String.slice(0, 500)
    }

    case Repo.get_by(StepResult,
           user_id: user_id,
           wizard_version: version,
           step_id: step_id
         ) do
      nil ->
        %StepResult{}
        |> StepResult.changeset(attrs)
        |> Repo.insert!()

      existing ->
        existing
        |> StepResult.changeset(attrs)
        |> Repo.update!()
    end
  end

  def failed_results(user_id, version) do
    results_for(user_id, version)
    |> Enum.filter(&(&1.outcome == "fail"))
  end

  defp load_file!(path) do
    path
    |> File.read!()
    |> Jason.decode!()
    |> normalize_wizard()
  end

  defp normalize_wizard(map) do
    steps =
      map
      |> Map.get("steps", [])
      |> Enum.map(fn step ->
        %{
          id: Map.fetch!(step, "id"),
          title: Map.fetch!(step, "title"),
          what: Map.get(step, "what", ""),
          path: Map.get(step, "path", "/admin/notingen"),
          anchor: Map.get(step, "anchor"),
          expect: Map.get(step, "expect", ""),
          safe_note: Map.get(step, "safe_note", "")
        }
      end)

    %{
      version: Map.fetch!(map, "version"),
      title: Map.get(map, "title", map["version"]),
      released_at: Map.get(map, "released_at", "1970-01-01"),
      summary: Map.get(map, "summary", ""),
      steps: steps
    }
  end
end
