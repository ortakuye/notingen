defmodule EAnyPanel.AgentGuide do
  @moduledoc """
  Copy-ready MCP / CLI / Skill snippets for the Botlar page.
  Placeholders only; never real tokens.
  """

  @skill_rel "skills/notingen/SKILL.md"
  @priv_skill_rel "skills/notingen/SKILL.md"

  def skill_markdown do
    path = skill_path()

    case File.read(path) do
      {:ok, body} -> body
      {:error, _} -> "# NOTINGEN skill missing\n"
    end
  end

  def skill_path do
    candidates = [
      Path.expand(@skill_rel, File.cwd!()),
      priv_skill_path(),
      Path.expand("../#{@skill_rel}", File.cwd!())
    ]

    Enum.find(candidates, List.last(candidates), &File.exists?/1)
  end

  def public_base_url do
    EAnyPanelWeb.Endpoint.url()
  rescue
    _ -> "https://notingen.com"
  end

  def mcp_url, do: public_base_url() <> "/mcp"

  def skill_url, do: public_base_url() <> "/skills/notingen/SKILL.md"

  def mcp_config_json do
    Jason.encode!(
      %{
        "mcpServers" => %{
          "NOTINGEN" => %{
            "url" => mcp_url(),
            "headers" => %{
              "Authorization" => "Bearer YOUR_NOTINGEN_TOKEN"
            }
          }
        }
      },
      pretty: true
    )
  end

  def cli_setup_snippet do
    """
    export NOTINGEN_URL=#{public_base_url()}
    export NOTINGEN_TOKEN=YOUR_NOTINGEN_TOKEN
    python3 cli/notingen status
    python3 cli/notingen notes add --title "Fikir" --body "Ilk taslak #Fikri"
    python3 cli/notingen notes search Fikri
    python3 cli/notingen hashtags
    python3 cli/notingen coach roster
    python3 cli/notingen coach add --name "Ali" --jersey 10
    python3 cli/notingen coach homework --title "Gunde 5 dk sol ayak duvar pasi"
    python3 cli/notingen coach progress
    """
    |> String.trim()
  end

  def rest_example_snippet do
    """
    curl -sS #{public_base_url()}/api/hub/notes \\
      -H "Authorization: Bearer YOUR_NOTINGEN_TOKEN"

    curl -sS #{public_base_url()}/api/hub/notes \\
      -H "Authorization: Bearer YOUR_NOTINGEN_TOKEN" \\
      -H "Content-Type: application/json" \\
      -d '{"title":"Fikir","body":"Ilk taslak #Fikri","tags":"Fikri"}'
    """
    |> String.trim()
  end

  defp priv_skill_path do
    case :code.priv_dir(:e_any_panel) do
      path when is_list(path) -> Path.join(List.to_string(path), @priv_skill_rel)
      _ -> Path.expand("priv/#{@priv_skill_rel}", File.cwd!())
    end
  end
end
