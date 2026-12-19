defmodule EAnyPanelWeb.FeedLive do
  use EAnyPanelWeb, :live_view

  alias EAnyPanel.Social

  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    posts = Social.feed_for(user.id)

    {:ok,
     assign(socket,
       current_scope: %{user: user},
       page_title: "Akış",
       posts: posts,
       comment_drafts: %{},
       follow_q: ""
     )}
  end

  def handle_event("like", %{"id" => id}, socket) do
    {:ok, _} = Social.like!(socket.assigns.current_user.id, String.to_integer(id))
    {:noreply, refresh(socket)}
  end

  def handle_event("unlike", %{"id" => id}, socket) do
    Social.unlike!(socket.assigns.current_user.id, String.to_integer(id))
    {:noreply, refresh(socket)}
  end

  def handle_event("comment", %{"post_id" => id, "body" => body}, socket) do
    case Social.comment!(socket.assigns.current_user.id, String.to_integer(id), body) do
      {:ok, _} -> {:noreply, refresh(socket)}
      {:error, _} -> {:noreply, put_flash(socket, :error, "Yorum eklenemedi")}
    end
  end

  def handle_event("follow", %{"id" => id}, socket) do
    Social.follow!(socket.assigns.current_user.id, String.to_integer(id))
    {:noreply, put_flash(refresh(socket), :info, "Takip edildi")}
  end

  def handle_event("search_follow", %{"q" => q}, socket) do
    peers =
      if String.trim(q) == "" do
        []
      else
        EAnyPanel.Messaging.searchable_peers(socket.assigns.current_user.id, q)
      end

    {:noreply, assign(socket, follow_q: q, follow_results: peers)}
  end

  defp refresh(socket) do
    assign(socket, posts: Social.feed_for(socket.assigns.current_user.id))
  end

  def render(assigns) do
    assigns = assign_new(assigns, :follow_results, fn -> [] end)

    ~H"""
    <EAnyPanelWeb.MobileShell.shell
      flash={@flash}
      scope={@current_scope}
      current="feed"
      title="Akış"
      show_fab={false}
    >
      <section id="feed-home" class="grid gap-4">
        <p class="text-sm opacity-70">
          Yalnızca açıkça paylaşılmış notlar görünür. Gizli notlar ve şifreler asla akışa girmez.
        </p>

        <form id="feed-follow-search" phx-change="search_follow" class="grid gap-2">
          <input
            id="feed-follow-input"
            type="search"
            name="q"
            value={@follow_q}
            placeholder="Takip etmek için e-posta ara"
            class="input input-bordered min-h-11 w-full"
          />
        </form>
        <div :if={@follow_results != []} id="feed-follow-results" class="grid gap-1">
          <button
            :for={u <- @follow_results}
            id={"follow-#{u.id}"}
            type="button"
            class="btn btn-outline btn-sm min-h-11 justify-start"
            phx-click="follow"
            phx-value-id={u.id}
          >
            Takip et · {u.email}
          </button>
        </div>

        <div
          :if={@posts == []}
          id="feed-empty"
          class="flex flex-col items-center gap-2 py-10 text-center text-sm opacity-80"
        >
          <.chip id="feed-empty-slogan" name="merry" />
          <p class="opacity-70">
            {gettext("No shares yet. Make a note public to see it here.")}
          </p>
        </div>

        <article
          :for={post <- @posts}
          id={"feed-post-#{post.id}"}
          class="rounded-xl border border-base-300 bg-base-100 p-4"
        >
          <p class="text-xs opacity-60">{post.user && post.user.email} · {post.visibility}</p>
          <p class="mt-2 whitespace-pre-wrap text-sm">{post.body}</p>
          <div class="mt-3 flex flex-wrap gap-2">
            <button
              type="button"
              id={"like-#{post.id}"}
              class="btn btn-ghost btn-sm min-h-11"
              phx-click={if liked?(post, @current_user.id), do: "unlike", else: "like"}
              phx-value-id={post.id}
            >
              ♥ {length(post.likes)}
            </button>
          </div>
          <div id={"comments-#{post.id}"} class="mt-3 grid gap-2">
            <p :for={c <- post.comments} class="text-sm">
              <span class="font-medium">{c.user && c.user.email}:</span> {c.body}
            </p>
            <form phx-submit="comment" class="flex gap-2">
              <input type="hidden" name="post_id" value={post.id} />
              <input
                name="body"
                class="input input-bordered min-h-11 flex-1"
                placeholder="Yorum yaz"
                required
              />
              <button class="btn btn-primary min-h-11" type="submit">Gönder</button>
            </form>
          </div>
        </article>
      </section>
    </EAnyPanelWeb.MobileShell.shell>
    """
  end

  defp liked?(post, user_id), do: Enum.any?(post.likes, &(&1.user_id == user_id))
end
