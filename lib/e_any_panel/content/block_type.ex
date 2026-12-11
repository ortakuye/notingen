defmodule EAnyPanel.Content.BlockType do
  @moduledoc """
  Behaviour for pluggable content blocks. New modules register here without
  changing the editor core.
  """

  @type attrs :: map()

  @callback type() :: String.t()
  @callback label() :: String.t()
  @callback shareable?() :: boolean()
  @callback default_attrs() :: attrs()
  @callback validate_attrs(attrs()) :: {:ok, attrs()} | {:error, term()}
  @callback to_markdown(%EAnyPanel.Content.Block{}) :: String.t()
  @callback view_keys() :: [atom()]

  defmacro __using__(opts) do
    type = Keyword.fetch!(opts, :type)
    label = Keyword.fetch!(opts, :label)
    shareable? = Keyword.get(opts, :shareable?, true)
    view_keys = Keyword.get(opts, :view_keys, [])

    quote do
      @behaviour EAnyPanel.Content.BlockType

      def type, do: unquote(type)
      def label, do: unquote(label)
      def shareable?, do: unquote(shareable?)
      def view_keys, do: unquote(view_keys)
      def default_attrs, do: %{}

      def validate_attrs(attrs) when is_map(attrs), do: {:ok, attrs}
      def validate_attrs(_), do: {:error, :invalid_attrs}

      def to_markdown(%EAnyPanel.Content.Block{attrs: attrs}) do
        Map.get(attrs || %{}, "text") || Map.get(attrs || %{}, "title") || ""
      end

      defoverridable default_attrs: 0,
                     validate_attrs: 1,
                     to_markdown: 1,
                     view_keys: 0
    end
  end
end
