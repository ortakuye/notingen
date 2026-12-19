defmodule EAnyPanelWeb.QuickSwitcherHook do
  @moduledoc """
  Ctrl+K command field (SAP OK-code style) with Twitter `#` / `@` actions.

  Ctrl+Y yank stays in Tauri/CLI — not handled here.
  """
  import Phoenix.LiveView

  alias EAnyPanel.Command

  def on_mount(:default, _params, _session, socket) do
    {:cont, attach_hook(socket, :quick_switcher, :handle_event, &handle_event/3)}
  end

  defp handle_event("quick_switch", %{"q" => q}, socket) do
    user = socket.assigns[:current_user]

    items =
      if user do
        Command.suggest(user.id, q)
      else
        []
      end

    {:halt, push_event(socket, "quick_switch:results", %{items: items, q: q})}
  end

  defp handle_event("quick_switch_run", %{"run" => run, "payload" => payload}, socket) do
    user = socket.assigns[:current_user]

    socket =
      if user do
        case Command.run(user.id, run, payload || %{}) do
          {:ok, %{navigate: path} = result} ->
            socket =
              if flash = result[:flash] do
                put_flash(socket, :info, flash)
              else
                socket
              end

            push_navigate(socket, to: path)

          {:error, _} ->
            put_flash(socket, :error, "Command failed")
        end
      else
        socket
      end

    {:halt, socket}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}
end
