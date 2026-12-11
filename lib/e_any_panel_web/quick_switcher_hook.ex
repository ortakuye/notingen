defmodule EAnyPanelWeb.QuickSwitcherHook do
  import Phoenix.LiveView
  use EAnyPanelWeb, :verified_routes

  def on_mount(:default, _params, _session, socket) do
    {:cont, attach_hook(socket, :quick_switcher, :handle_event, &handle_event/3)}
  end

  defp handle_event("quick_switch", %{"q" => q}, socket) do
    q = String.downcase(String.trim(q || ""))

    items =
      [
        %{label: "Notlar", href: ~p"/admin/notingen"},
        %{label: "Yapılacaklar", href: ~p"/admin/notingen?view=todos"},
        %{label: "Alışveriş", href: ~p"/admin/notingen?view=shopping"},
        %{label: "Bağlantılar", href: ~p"/admin/notingen?view=links"},
        %{label: "Fiyatlar", href: ~p"/admin/notingen?view=prices"},
        %{label: "Mesajlar", href: ~p"/admin/messages"},
        %{label: "Akış", href: ~p"/admin/feed"},
        %{label: "Onaylar", href: ~p"/admin/approvals"},
        %{label: "Eşleşme", href: ~p"/admin/match"},
        %{label: "Şifreler", href: ~p"/admin/passwords"},
        %{label: "NOTINGEN", href: ~p"/admin/notingen"},
        %{label: "Alışveriş", href: ~p"/admin/notingen?view=shopping"},
        %{label: "Yapılacaklar", href: ~p"/admin/notingen?view=todos"},
        %{label: "Fiyatlar", href: ~p"/admin/notingen?view=prices"},
        %{label: "Ops panel", href: ~p"/admin/dashboard"}
      ]
      |> Enum.filter(fn item -> q == "" or String.contains?(String.downcase(item.label), q) end)
      |> Enum.take(8)

    {:halt, push_event(socket, "quick_switch:results", %{items: items})}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}
end
