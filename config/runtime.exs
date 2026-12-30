import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/e_any_panel start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :e_any_panel, EAnyPanelWeb.Endpoint, server: true
end

held_handles =
  (System.get_env("NOTINGEN_BLOG_HOLD_HANDLES") || "")
  |> String.split(",", trim: true)
  |> Enum.map(&String.trim/1)
  |> Enum.reject(&(&1 == ""))

config :e_any_panel, :blog_held_handles, held_handles

config :e_any_panel, EAnyPanel.Sources.Instagram,
  app_id: System.get_env("INSTAGRAM_APP_ID"),
  app_secret: System.get_env("INSTAGRAM_APP_SECRET")

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :e_any_panel, EAnyPanel.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    # For machines with several cores, consider starting multiple pools of `pool_size`
    # pool_count: 4,
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")
  scheme = System.get_env("PHX_SCHEME") || "https"

  url_port =
    case System.get_env("PHX_URL_PORT") do
      nil -> if scheme == "http", do: port, else: 443
      value -> String.to_integer(value)
    end

  config :e_any_panel, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :e_any_panel, EAnyPanelWeb.Endpoint,
    url: [host: host, port: url_port, scheme: scheme],
    # Platform hosts + tenant custom domains / *.notingen.com (see OriginCheck)
    check_origin: {EAnyPanelWeb.OriginCheck, :allowed?, []},
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :e_any_panel, EAnyPanelWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://hexdocs.pm/plug/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :e_any_panel, EAnyPanelWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.
end

# --- Cloak vault (AES-256-GCM) -------------------------------------------
cloak_key =
  System.get_env("CLOAK_KEY") ||
    raise """
    environment variable CLOAK_KEY is missing.
    Generate one with: openssl rand -base64 32
    """

config :e_any_panel, EAnyPanel.Vault,
  ciphers: [
    default: {Cloak.Ciphers.AES.GCM, tag: "AES.GCM.V1", key: Base.decode64!(cloak_key)}
  ]

# Infisical Cloud backend. Machine Identity credentials stay in the runtime environment only.
config :e_any_panel, EAnyPanel.SecretsService,
  api_url: System.get_env("INFISICAL_API_URL", "https://us.infisical.com"),
  project_id: System.get_env("INFISICAL_PROJECT_ID"),
  client_id: System.get_env("INFISICAL_CLIENT_ID"),
  client_secret: System.get_env("INFISICAL_CLIENT_SECRET"),
  token_auth_token: System.get_env("INFISICAL_TOKEN_AUTH_TOKEN")

# Personal toolkit: plaintext Markdown/TSV mirror, reminder webhook, price checks.
# The database copy of note bodies stays Cloak-encrypted. The mirror directory
# is a private volume; do not point it at a public folder.
notingen_files_root =
  System.get_env("NOTINGEN_FILES_DIR") ||
    case config_env() do
      :test -> Path.join(System.tmp_dir!(), "notingen-test-files")
      :prod -> "/data/notingen"
      _ -> Path.expand("priv/notingen_files")
    end

config :e_any_panel, EAnyPanel.Documents, root: notingen_files_root

skill_path_upload_dir = System.get_env("SKILL_PATH_UPLOAD_DIR") || notingen_files_root

config :e_any_panel, EAnyPanel.SkillPath.Media,
  upload_dir: skill_path_upload_dir,
  max_video_bytes: String.to_integer(System.get_env("SKILL_PATH_MAX_VIDEO_BYTES") || "50000000"),
  max_photo_bytes: String.to_integer(System.get_env("SKILL_PATH_MAX_PHOTO_BYTES") || "10000000")

config :e_any_panel, EAnyPanel.Reminders.Scheduler,
  enabled: config_env() != :test and System.get_env("REMINDER_SCHEDULER", "true") != "false",
  interval_ms: String.to_integer(System.get_env("REMINDER_CHECK_INTERVAL_MS") || "60000")

config :e_any_panel, EAnyPanel.Prices.Scheduler,
  enabled: config_env() != :test and System.get_env("PRICE_SCHEDULER", "true") != "false",
  interval_ms: String.to_integer(System.get_env("PRICE_CHECK_INTERVAL_MS") || "21600000")

config :e_any_panel, EAnyPanel.Capabilities.Scheduler,
  enabled: config_env() != :test and System.get_env("CAPABILITY_SCHEDULER", "true") != "false",
  interval_ms: String.to_integer(System.get_env("CAPABILITY_CHECK_INTERVAL_MS") || "60000")

config :e_any_panel, EAnyPanel.Sources.Scheduler,
  enabled: config_env() != :test and System.get_env("SOURCE_SCHEDULER", "true") != "false"

config :e_any_panel, :reminder_webhook_url, System.get_env("REMINDER_WEBHOOK_URL")

config :e_any_panel,
       :vaultwarden_url,
       System.get_env("VAULTWARDEN_URL") || "https://vault.notingen.com"

# Deploy approval gate. Secrets stay in the environment; never commit them.
# Dev/test fall back to local placeholders and warn. Production refuses to
# sign tickets when NOTINGEN_DEPLOY_GATE_SECRET is missing.
deploy_gate_secret =
  case {System.get_env("NOTINGEN_DEPLOY_GATE_SECRET"), config_env()} do
    {secret, _} when is_binary(secret) and secret != "" ->
      secret

    {_, :test} ->
      "test-deploy-gate-secret"

    {_, :dev} ->
      IO.warn(
        "NOTINGEN_DEPLOY_GATE_SECRET missing; using a local dev placeholder. Do not use this in production."
      )

      "dev-only-notingen-deploy-gate-secret"

    _ ->
      nil
  end

deploy_api_token =
  case {System.get_env("NOTINGEN_DEPLOY_API_TOKEN"), config_env()} do
    {token, _} when is_binary(token) and token != "" ->
      token

    {_, :test} ->
      "test-deploy-api-token"

    {_, :dev} ->
      IO.warn(
        "NOTINGEN_DEPLOY_API_TOKEN missing; using a local dev placeholder. Admin API tokens still work."
      )

      "dev-only-notingen-deploy-api-token"

    _ ->
      nil
  end

deployer_token =
  case {System.get_env("NOTINGEN_DEPLOYER_TOKEN"), config_env()} do
    {token, _} when is_binary(token) and token != "" ->
      token

    {_, :test} ->
      "test-deployer-token"

    {_, :dev} ->
      IO.warn(
        "NOTINGEN_DEPLOYER_TOKEN missing; using a local dev placeholder. Do not use this in production."
      )

      "dev-only-notingen-deployer-token"

    _ ->
      nil
  end

config :e_any_panel, EAnyPanel.DeployGate,
  secret: deploy_gate_secret,
  api_token: deploy_api_token,
  deployer_token: deployer_token,
  github_repo: System.get_env("NOTINGEN_GITHUB_REPO") || "ortakuye/notingen"

config :e_any_panel, :http_guard_resolve_dns, config_env() != :test

# Microsoft Graph OneNote — optional, on-demand reads only. Never commit tokens.
config :e_any_panel, EAnyPanel.Integrations.OneNote,
  client_id: System.get_env("MICROSOFT_GRAPH_CLIENT_ID"),
  access_token: System.get_env("MICROSOFT_GRAPH_ACCESS_TOKEN"),
  tenant: System.get_env("MICROSOFT_GRAPH_TENANT", "consumers")

# Self-host node identity. Defaults keep the current full install unchanged.
# Isolated / modular nodes set NOTINGEN_ENABLED_MODULES (for example "onay").
deployment_mode =
  case String.downcase(String.trim(System.get_env("NOTINGEN_DEPLOYMENT_MODE") || "full")) do
    mode when mode in ["full", "isolated", "modular"] -> mode
    _ -> "full"
  end

enabled_modules =
  (System.get_env("NOTINGEN_ENABLED_MODULES") || "all")
  |> String.split([",", " ", ";"], trim: true)
  |> Enum.map(&String.downcase/1)
  |> case do
    [] -> ["all"]
    list -> list
  end

config :e_any_panel, EAnyPanel.Node,
  name: System.get_env("NOTINGEN_NODE_NAME") || "NOTINGEN",
  deployment_mode: deployment_mode,
  enabled_modules: enabled_modules

extra_hosts =
  (System.get_env("NOTINGEN_ALLOWED_HOSTS") || "")
  |> String.split([",", " "], trim: true)
  |> Enum.map(&String.downcase/1)

config :e_any_panel, :self_host_hosts, extra_hosts
