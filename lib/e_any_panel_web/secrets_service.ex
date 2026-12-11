defmodule EAnyPanelWeb.SecretsService do
  @moduledoc "Infisical Cloud adapter. Browser never calls Infisical directly."
  @cfg Application.compile_env(:e_any_panel, __MODULE__, [])
  @default_environment "dev"
  @default_path "/"

  def list_secrets_metadata(opts \\ []) do
    with {:ok, token} <- access_token() do
      query = %{
        projectId: cfg(:project_id),
        environment: Keyword.get(opts, :env, @default_environment),
        secretPath: Keyword.get(opts, :secret_path, @default_path),
        viewSecretValue: "false",
        recursive: "false"
      }

      request(:get, "/api/v4/secrets", token, params: query)
      |> map_response(fn body ->
        secrets = body["secrets"] || []

        Enum.map(secrets, fn s ->
          Map.take(s, [
            "id",
            "_id",
            "secretKey",
            "secretPath",
            "environment",
            "type",
            "version",
            "createdAt",
            "updatedAt",
            "secretComment"
          ])
          |> Map.put("value", nil)
        end)
      end)
    end
  end

  def get_secret_value(name, env \\ @default_environment, secret_path \\ @default_path) do
    with {:ok, token} <- access_token() do
      request(:get, "/api/v4/secrets/#{URI.encode(name)}", token,
        params: %{
          projectId: cfg(:project_id),
          environment: env,
          secretPath: secret_path,
          type: "shared",
          viewSecretValue: "true"
        }
      )
      |> map_response(fn body -> get_in(body, ["secret", "secretValue"]) end)
    end
  end

  def create_secret(attrs) when is_map(attrs) do
    with {:ok, token} <- access_token() do
      name = attrs["secretKey"] || attrs[:secret_key]

      body = %{
        projectId: cfg(:project_id),
        environment: attrs["environment"] || attrs[:environment] || @default_environment,
        secretPath: attrs["secretPath"] || attrs[:secret_path] || @default_path,
        secretValue: attrs["secretValue"] || attrs[:secret_value] || "",
        secretComment: attrs["secretComment"] || attrs[:description] || "",
        type: "shared"
      }

      request(:post, "/api/v4/secrets/#{URI.encode(name || "")}", token, json: body)
      |> map_response(fn _ ->
        %{name: name, environment: body.environment, secret_path: body.secretPath}
      end)
    end
  end

  def update_secret(name, attrs, env \\ @default_environment, secret_path \\ @default_path) do
    with {:ok, token} <- access_token() do
      body = %{
        projectId: cfg(:project_id),
        environment: env,
        secretPath: secret_path,
        type: "shared",
        secretValue: attrs["secretValue"] || attrs[:secret_value] || "",
        secretComment: attrs["secretComment"] || attrs[:description] || ""
      }

      request(:patch, "/api/v4/secrets/#{URI.encode(name)}", token, json: body)
      |> map_response(fn _ -> :ok end)
    end
  end

  def delete_secret(name, env \\ @default_environment, secret_path \\ @default_path) do
    with {:ok, token} <- access_token() do
      body = %{
        projectId: cfg(:project_id),
        environment: env,
        secretPath: secret_path,
        type: "shared"
      }

      request(:delete, "/api/v4/secrets/#{URI.encode(name)}", token, json: body)
      |> map_response(fn _ -> :ok end)
    end
  end

  def healthcheck do
    case access_token() do
      {:ok, token} ->
        request(:get, "/api/v4/secrets", token,
          params: %{
            projectId: cfg(:project_id),
            environment: @default_environment,
            secretPath: @default_path,
            viewSecretValue: "false"
          }
        )
        |> case do
          {:ok, _} -> :ok
          {:error, _} = e -> e
        end

      {:error, _} = e ->
        e
    end
  end

  defp access_token, do: universal_auth_login()

  defp universal_auth_login do
    client_id = cfg(:client_id)
    client_secret = cfg(:client_secret)

    if blank?(client_id) or blank?(client_secret) do
      {:error, :not_configured}
    else
      case Req.post(api_url() <> "/api/v1/auth/universal-auth/login",
             form: [clientId: client_id, clientSecret: client_secret],
             receive_timeout: 8_000
           ) do
        {:ok, %{status: s, body: %{"accessToken" => token}}} when s in 200..299 -> {:ok, token}
        {:ok, %{status: s}} -> {:error, {:infisical_auth, s}}
        {:error, _} -> {:error, :unavailable}
      end
    end
  end

  defp request(method, path, token, opts) do
    url = api_url() <> path

    opts =
      Keyword.merge(
        [headers: [{"authorization", "Bearer " <> token}], receive_timeout: 8_000],
        opts
      )

    result = apply(Req, method, [url, opts])

    case result do
      {:ok, %{status: s, body: body}} when s in 200..299 -> {:ok, body}
      {:ok, %{status: s}} -> {:error, {:infisical_api, s}}
      {:error, _} -> {:error, :unavailable}
    end
  end

  defp map_response({:ok, body}, fun), do: {:ok, fun.(body)}
  defp map_response({:error, _} = error, _fun), do: error
  defp cfg(key), do: Keyword.get(@cfg, key)
  defp api_url, do: cfg(:api_url) || "https://us.infisical.com"
  defp blank?(value), do: not is_binary(value) or String.trim(value) == ""
end
