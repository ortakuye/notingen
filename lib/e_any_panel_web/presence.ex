defmodule EAnyPanelWeb.Presence do
  use Phoenix.Presence,
    otp_app: :e_any_panel,
    pubsub_server: EAnyPanel.PubSub
end
