defmodule EAnyPanelWeb.QuickSwitcherHook do
  import Phoenix.LiveView

  def on_mount(:default, _params, _session, socket) do
    {:cont, attach_hook(socket, :quick_switcher, :handle_event, &handle_event/3)}
  end

  defp handle_event("quick_switch", %{"q" => q}, socket) do
    items =
      EAnyPanelWeb.MobileShell.switcher_entries()
      |> Enum.filter(&match_query?(&1, q))
      |> Enum.map(fn item -> %{label: item.label, href: item.href} end)

    {:halt, push_event(socket, "quick_switch:results", %{items: items})}
  end

  defp handle_event(_event, _params, socket), do: {:cont, socket}

  defp match_query?(item, q) do
    q = fold(q || "")

    q == "" or String.contains?(fold(item.label), q) or
      String.contains?(fold(item.keywords || ""), q)
  end

  defp fold(text) do
    text
    |> to_string()
    |> String.replace("İ", "i")
    |> String.replace("I", "i")
    |> String.downcase()
    |> String.replace("ı", "i")
    |> String.replace("ş", "s")
    |> String.replace("ğ", "g")
    |> String.replace("ü", "u")
    |> String.replace("ö", "o")
    |> String.replace("ç", "c")
    |> String.replace("\u0307", "")
  end
end
