defmodule EAnyPanel.Reminders.Notifier do
  @moduledoc """
  In-app reminder delivery, plus an optional webhook.

  Web push and email are not wired: there is no VAPID key or SMTP relay in
  this stack. Set `REMINDER_WEBHOOK_URL` to POST `{id, title, due_at}` when a
  reminder becomes due. The LiveView listens on `reminders:<user_id>`.
  """

  require Logger

  def deliver(reminder) do
    Phoenix.PubSub.broadcast(
      EAnyPanel.PubSub,
      "reminders:#{reminder.user_id}",
      {:reminder_due, reminder.id, reminder.title}
    )

    webhook(reminder)
    :ok
  end

  defp webhook(reminder) do
    case Application.get_env(:e_any_panel, :reminder_webhook_url) do
      url when is_binary(url) and url != "" ->
        payload = %{
          id: reminder.id,
          title: reminder.title,
          due_at: DateTime.to_iso8601(reminder.due_at)
        }

        Task.start(fn ->
          case Req.post(url,
                 finch: [name: Finch],
                 json: payload,
                 retry: false,
                 receive_timeout: 5_000
               ) do
            {:ok, %{status: status}} when status in 200..299 -> :ok
            other -> Logger.warning("reminder webhook failed: #{inspect(other)}")
          end
        end)

      _ ->
        :ok
    end
  end
end
