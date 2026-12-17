defmodule EAnyPanel.LocalTime do
  @moduledoc """
  Wall-clock time for the panel owner.

  Türkiye stays on UTC+3 all year, so a fixed offset is enough and does not
  need a time-zone database. Stored values remain UTC.
  """

  @offset_seconds 3 * 60 * 60

  def offset_seconds, do: @offset_seconds

  @doc """
  Reads a `datetime-local` value as Türkiye time and returns UTC.
  """
  def from_istanbul_input(value) when is_binary(value) do
    trimmed = String.trim(value)

    iso =
      cond do
        byte_size(trimmed) == 16 -> trimmed <> ":00"
        true -> trimmed
      end

    case NaiveDateTime.from_iso8601(iso) do
      {:ok, naive} ->
        utc =
          naive
          |> DateTime.from_naive!("Etc/UTC")
          |> DateTime.add(-@offset_seconds, :second)
          |> DateTime.truncate(:second)

        {:ok, utc}

      _ ->
        :error
    end
  end

  def from_istanbul_input(_), do: :error

  def to_istanbul_input(%DateTime{} = datetime) do
    datetime
    |> DateTime.add(@offset_seconds, :second)
    |> Calendar.strftime("%Y-%m-%dT%H:%M")
  end

  def to_istanbul_input(_), do: ""

  def format(%DateTime{} = datetime) do
    datetime
    |> DateTime.add(@offset_seconds, :second)
    |> Calendar.strftime("%d.%m.%Y %H:%M")
  end

  def format(_), do: ""

  @doc "Short İstanbul wall time for lists (day.month hour:minute)."
  def format_day_time(%DateTime{} = datetime) do
    datetime
    |> DateTime.add(@offset_seconds, :second)
    |> Calendar.strftime("%d.%m %H:%M")
  end

  def format_day_time(_), do: ""

  @doc "End of the İstanbul calendar day as UTC (for «vadesi bugün» quick add)."
  def end_of_today_utc do
    today = today()

    {:ok, naive} = NaiveDateTime.new(today.year, today.month, today.day, 23, 59, 0)

    naive
    |> DateTime.from_naive!("Etc/UTC")
    |> DateTime.add(-@offset_seconds, :second)
    |> DateTime.truncate(:second)
  end

  def today do
    DateTime.utc_now()
    |> DateTime.add(@offset_seconds, :second)
    |> DateTime.to_date()
  end

  @doc "Calendar date of a UTC DateTime in İstanbul."
  def today_for_dt(%DateTime{} = dt) do
    dt
    |> DateTime.add(@offset_seconds, :second)
    |> DateTime.to_date()
  end

  def today_for_dt(_), do: nil

  def current_month do
    today() |> Date.to_iso8601() |> String.slice(0, 7)
  end
end
