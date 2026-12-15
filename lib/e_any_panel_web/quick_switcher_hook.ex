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
        %{label: "Bugün", href: ~p"/admin/notingen/isler"},
        %{label: "Notlar", href: ~p"/admin/notingen"},
        %{label: "Dosyalar", href: ~p"/admin/notingen/dosyalar"},
        %{label: "Şifreler", href: ~p"/admin/passwords"},
        %{label: "Onaylar", href: ~p"/admin/approvals"},
        %{label: "Mesajlar", href: ~p"/admin/messages"},
        %{label: "Yapılacaklar", href: ~p"/admin/notingen?view=todos"},
        %{label: "Alışveriş", href: ~p"/admin/notingen?view=shopping"},
        %{label: "Bağlantılar", href: ~p"/admin/notingen?view=links"},
        %{label: "Fiyatlar", href: ~p"/admin/notingen?view=prices"},
        %{label: "Akış", href: ~p"/admin/feed"},
        %{label: "Eşleşme", href: ~p"/admin/match"},
        %{label: "NOTINGEN", href: ~p"/admin/notingen"},
        %{label: "Ops panel", href: ~p"/admin/dashboard"}
      ]
      |> Enum.filter(fn item -> q == "" or String.contains?(String.downcase(item.label), q) end)
      |> Enum.take(8)

    {:halt, push_event(socket, "quick_switch:results", %{items: items})}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}
end
