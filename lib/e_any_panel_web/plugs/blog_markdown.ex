defmodule EAnyPanelWeb.Plugs.BlogMarkdown do
  @moduledoc """
  Lets `Accept: text/markdown` reach the public blog as plain text.
  The controller still returns Markdown and keeps the same publish rules.
  """

  import Plug.Conn

  def init(opts), do: opts

  def call(conn, _opts) do
    accept = conn |> get_req_header("accept") |> List.first() |> to_string() |> String.downcase()

    if String.contains?(accept, "text/markdown") and not String.contains?(accept, "text/html") do
      conn
      |> put_req_header("accept", "text/plain")
      |> assign(:plain_format, :markdown)
    else
      conn
    end
  end
end
