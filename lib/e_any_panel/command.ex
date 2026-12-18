defmodule EAnyPanel.Command do
  @moduledoc """
  SAP GUI OK-code style command field + Twitter-style `#` / `@` shortcuts.

  Ctrl+Y (yank/selection) lives in Tauri/CLI — not duplicated here.
  Ctrl+K opens this command field.
  """

  alias EAnyPanel.{Hub, Messaging}
  alias EAnyPanel.Accounts.User
  alias EAnyPanelWeb.MobileShell

  @type item :: %{
          id: String.t(),
          kind: String.t(),
          label: String.t(),
          hint: String.t() | nil,
          href: String.t() | nil,
          run: String.t() | nil,
          payload: map()
        }

  @doc "Suggest command results for the current user and query."
  def suggest(user_id, q) when is_integer(user_id) do
    q = String.trim(q || "")

    cond do
      q == "" ->
        default_tcodes()

      String.starts_with?(q, "#") ->
        suggest_hashtags(user_id, q)

      String.starts_with?(q, "@") ->
        suggest_mentions(user_id, q)

      match?([_ | _], Regex.run(~r/\Ahttps?:\/\//i, q)) ->
        [
          item("link-url", "action", "Save link", q, nil, "link", %{"url" => q})
        ] ++ navigate_matches(q)

      true ->
        action_matches(user_id, q) ++
          navigate_matches(q) ++ tag_inline(user_id, q) ++ mention_inline(user_id, q)
    end
    |> Enum.uniq_by(& &1.id)
    |> Enum.take(12)
  end

  @doc "Execute a run action. Returns `{:ok, result}` or `{:error, reason}`."
  def run(user_id, "note", %{"title" => title} = payload) do
    body = Map.get(payload, "body") || ""
    tags = Map.get(payload, "tags") || ""

    case Hub.save(user_id, nil, %{
           "kind" => "note",
           "title" => title_or_default(title, body),
           "body" => body,
           "tags" => tags,
           "status" => "open",
           "pinned" => false
         }) do
      {:ok, note} -> {:ok, %{navigate: "/admin/notingen/n/#{note.id}", flash: "Note created"}}
      {:error, _} -> {:error, :save_failed}
    end
  end

  def run(user_id, "link", %{"url" => url} = payload) when is_binary(url) do
    title = Map.get(payload, "title") || url

    case Hub.save(user_id, nil, %{
           "kind" => "link",
           "title" => title,
           "url" => url,
           "body" => "",
           "status" => "open",
           "pinned" => false
         }) do
      {:ok, _} -> {:ok, %{navigate: "/admin/notingen?view=links", flash: "Link saved"}}
      {:error, _} -> {:error, :save_failed}
    end
  end

  def run(user_id, "message", %{"peer_id" => peer_id}) do
    peer_id = to_int(peer_id)

    case Messaging.ensure_direct(user_id, peer_id) do
      {:ok, conv} -> {:ok, %{navigate: "/admin/messages/#{conv.id}"}}
      {:error, _} -> {:error, :peer}
    end
  end

  def run(_user_id, _run, _payload), do: {:error, :unknown}

  defp suggest_hashtags(user_id, q) do
    needle = q |> String.trim_leading("#") |> String.downcase()
    tags = list_user_tags(user_id)

    matched =
      tags
      |> Enum.filter(fn t -> needle == "" or String.contains?(String.downcase(t), needle) end)
      |> Enum.take(8)
      |> Enum.map(fn t ->
        item(
          "tag-#{t}",
          "tag",
          "##{t}",
          "Filter notes",
          "/admin/notingen?tag=#{URI.encode(t)}",
          nil,
          %{}
        )
      end)

    create =
      if needle != "" and needle not in Enum.map(tags, &String.downcase/1) do
        [
          item(
            "tag-new-#{needle}",
            "action",
            "New note ##{needle}",
            "Create tagged note",
            nil,
            "note",
            %{"title" => needle, "body" => "", "tags" => needle}
          )
        ]
      else
        []
      end

    matched ++ create
  end

  defp suggest_mentions(user_id, q) do
    needle = q |> String.trim_leading("@") |> String.trim()

    Messaging.searchable_peers(user_id, needle)
    |> Enum.take(8)
    |> Enum.map(fn %User{} = u ->
      label = mention_label(u)
      item("user-#{u.id}", "mention", "@#{label}", u.email, nil, "message", %{"peer_id" => u.id})
    end)
  end

  defp tag_inline(user_id, q) do
    # Also surface # matches when query contains a hashtag mid-string
    case Regex.run(~r/#([\p{L}\p{N}_-]+)/u, q) do
      [_, tag] -> suggest_hashtags(user_id, "#" <> tag)
      _ -> []
    end
  end

  defp mention_inline(user_id, q) do
    case Regex.run(~r/@([\p{L}\p{N}_.-]+)/u, q) do
      [_, name] -> suggest_mentions(user_id, "@" <> name)
      _ -> []
    end
  end

  defp action_matches(user_id, q) do
    folded = fold(q)

    note_action =
      cond do
        String.starts_with?(folded, "not ") or String.starts_with?(folded, "note ") ->
          title = q |> String.replace(~r/\A(not|note)\s+/iu, "") |> String.trim()

          [
            item("act-note", "action", "New note: #{title}", nil, nil, "note", %{
              "title" => title,
              "body" => "",
              "tags" => ""
            })
          ]

        String.starts_with?(folded, "link ") ->
          url = q |> String.replace(~r/\Alink\s+/iu, "") |> String.trim()

          if url != "" do
            [item("act-link", "action", "Save link", url, nil, "link", %{"url" => url})]
          else
            []
          end

        true ->
          []
      end

    # Bare create when query looks like a note title intent
    _ = user_id
    note_action
  end

  defp navigate_matches(q) do
    MobileShell.switcher_entries()
    |> Enum.filter(&match_nav?(&1, q))
    |> Enum.map(fn e ->
      item("nav-#{e.href}", "nav", e.label, nil, e.href, nil, %{})
    end)
  end

  defp default_tcodes do
    [
      item("tc-not", "tcode", "NOT", "Notes", "/admin/notingen", nil, %{}),
      item("tc-gel", "tcode", "GEL", "Inbox / requests", "/admin/notingen/gelen", nil, %{}),
      item("tc-bug", "tcode", "BUG", "Today / work", "/admin/notingen/isler", nil, %{}),
      item("tc-ony", "tcode", "ONY", "Approvals", "/admin/approvals", nil, %{}),
      item("tc-msg", "tcode", "MSG", "Messages", "/admin/messages", nil, %{}),
      item("tc-pwd", "tcode", "PWD", "Passwords", "/admin/passwords", nil, %{}),
      item("hint-hash", "hint", "#tag", "Filter or create by hashtag", nil, nil, %{}),
      item("hint-at", "hint", "@user", "Message someone", nil, nil, %{})
    ]
  end

  defp list_user_tags(user_id) do
    Hub.list(user_id, "note", "", "")
    |> Enum.flat_map(fn e ->
      (e.tags || "")
      |> String.split([",", " ", "#"], trim: true)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
    end)
    |> Enum.uniq_by(&String.downcase/1)
    |> Enum.sort_by(&String.downcase/1)
  end

  defp match_nav?(item, q) do
    q = fold(q)

    q == "" or String.contains?(fold(item.label), q) or
      String.contains?(fold(item.keywords || ""), q) or
      tcode_match?(item, q)
  end

  defp tcode_match?(item, q) do
    aliases = %{
      "not" => "notes",
      "note" => "notes",
      "gel" => "inbox",
      "gelen" => "inbox",
      "bug" => "today",
      "bugun" => "today",
      "isler" => "today",
      "ony" => "approvals",
      "onay" => "approvals",
      "msg" => "messages",
      "mesaj" => "messages",
      "pwd" => "passwords",
      "sifre" => "passwords"
    }

    target = Map.get(aliases, q)
    target && String.contains?(fold(item.keywords || ""), target)
  end

  defp item(id, kind, label, hint, href, run, payload) do
    %{
      id: id,
      kind: kind,
      label: label,
      hint: hint,
      href: href,
      run: run,
      payload: payload || %{}
    }
  end

  defp mention_label(%User{username: username}) when is_binary(username) and username != "",
    do: username

  defp mention_label(%User{email: email}) when is_binary(email),
    do: email |> String.split("@") |> hd()

  defp mention_label(_), do: "user"

  defp title_or_default(title, body) do
    title = String.trim(to_string(title || ""))

    cond do
      title != "" ->
        title

      true ->
        body
        |> to_string()
        |> String.split("\n", parts: 2)
        |> hd()
        |> String.trim()
        |> case do
          "" -> "New note"
          t -> String.slice(t, 0, 80)
        end
    end
  end

  defp to_int(v) when is_integer(v), do: v
  defp to_int(v) when is_binary(v), do: String.to_integer(v)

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
