defmodule Mix.Tasks.Notingen.Blog.Claim do
  @shortdoc "Assign a held blog handle to a user id"
  @moduledoc """
  Assigns a handle listed in NOTINGEN_BLOG_HOLD_HANDLES to one user.

      mix notingen.blog.claim HANDLE USER_ID

  The handle stays closed to everyone else until it is held in that env var.
  Do not guess the user. Pass the numeric id from the live database.
  """
  use Mix.Task

  @impl Mix.Task
  def run([handle, user_id]) do
    Mix.Task.run("app.start")

    case Integer.parse(user_id) do
      {id, ""} ->
        case EAnyPanel.Blog.assign_held_handle(id, handle) do
          {:ok, site} -> Mix.shell().info("Assigned #{site.handle} to user #{id}")
          {:error, reason} -> Mix.raise("Could not assign handle: #{inspect(reason)}")
        end

      _ ->
        Mix.raise("USER_ID must be an integer")
    end
  end

  def run(_) do
    Mix.raise("Usage: mix notingen.blog.claim HANDLE USER_ID")
  end
end
