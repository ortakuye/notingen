defmodule EAnyPanelWeb.NoteQueryCountTest do
  use EAnyPanelWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias EAnyPanel.{Accounts, Hub}

  test "list and open stay within the query budget and the list omits the body tail", %{
    conn: conn
  } do
    user =
      Accounts.create_user!(%{
        email: "qc#{System.unique_integer([:positive])}@test.local",
        password: "Testing123!",
        role: "viewer"
      })

    tail = "KUYRUKMETNI"
    body = String.duplicate("kelime ", 40) <> tail

    {:ok, note} =
      Hub.save(user.id, nil, %{
        "kind" => "note",
        "title" => "Sayım",
        "body" => body,
        "status" => "open"
      })

    conn = Plug.Test.init_test_session(conn, %{user_id: user.id})
    counter = :counters.new(1, [])
    handler = "note-query-count-#{System.unique_integer([:positive])}"

    {:ok, sources} = Agent.start_link(fn -> %{} end)

    :telemetry.attach(
      handler,
      [:e_any_panel, :repo, :query],
      fn _, _, meta, _ ->
        :counters.add(counter, 1, 1)
        source = meta[:source] || "?"
        Agent.update(sources, fn map -> Map.update(map, source, 1, &(&1 + 1)) end)
      end,
      nil
    )

    {:ok, view, html} = live(conn, ~p"/admin/notingen")
    list_count = :counters.get(counter, 1)
    {:ok, _note_view, open_html} = live(conn, ~p"/admin/notingen/n/#{note.id}")
    open_count = :counters.get(counter, 1) - list_count
    :telemetry.detach(handler)

    refute html =~ tail
    assert open_html =~ tail
    assert has_element?(view, "#simple-note-#{note.id}")
    assert list_count <= 140
    assert open_count <= 110
  end
end
