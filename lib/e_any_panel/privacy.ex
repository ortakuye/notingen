defmodule EAnyPanel.Privacy do
  @moduledoc """
  Authorization for personal items. Everything personal is private unless the
  owner explicitly shared that one item. Passwords are never shareable.
  """

  alias EAnyPanel.HubEntry
  alias EAnyPanel.PersonalPassword
  alias EAnyPanel.Panel.Secret

  @shareable_types ~w(hub_entry note list link file price post)
  @visibilities ~w(private followers public)

  def visibilities, do: @visibilities
  def shareable_types, do: @shareable_types

  def never_shareable?(%PersonalPassword{}), do: true
  def never_shareable?(%Secret{}), do: true
  def never_shareable?(%EAnyPanel.Content.Block{type: "password"}), do: true
  def never_shareable?(%EAnyPanel.Content.Block{type: "domain"}), do: true
  def never_shareable?(%EAnyPanel.Content.Block{shareable: false}), do: true
  def never_shareable?({:password, _}), do: true
  def never_shareable?({:secret, _}), do: true
  def never_shareable?("password"), do: true
  def never_shareable?("personal_password"), do: true
  def never_shareable?("secret"), do: true
  def never_shareable?(_), do: false

  def visibility(%HubEntry{visibility: vis}) when vis in @visibilities, do: vis
  def visibility(%HubEntry{}), do: "private"
  def visibility(%{visibility: vis}) when vis in @visibilities, do: vis
  def visibility(_), do: "private"

  def can_read?(nil, item), do: public?(item)

  def can_read?(%{id: user_id}, %{user_id: user_id}), do: true

  def can_read?(%{id: viewer_id}, item) do
    case visibility(item) do
      "public" -> true
      "followers" -> followers_visible?(viewer_id, item)
      _ -> false
    end
  end

  def can_read?(_, _), do: false

  def can_share?(actor, item) do
    cond do
      never_shareable?(item) -> false
      is_nil(actor) -> false
      Map.get(item, :user_id) == actor.id -> true
      true -> false
    end
  end

  def authorize_read!(actor, item) do
    if can_read?(actor, item), do: :ok, else: {:error, :not_found}
  end

  def authorize_share!(actor, item) do
    cond do
      never_shareable?(item) -> {:error, :forbidden_password}
      can_share?(actor, item) -> :ok
      true -> {:error, :forbidden}
    end
  end

  def deny_password_share!(item_or_type) do
    if never_shareable?(item_or_type) do
      {:error, :forbidden_password}
    else
      :ok
    end
  end

  def public?(%HubEntry{visibility: "public", public_slug: slug})
      when is_binary(slug) and slug != "",
      do: true

  def public?(%{visibility: "public"}), do: true
  def public?(_), do: false

  # followers visibility: only people who follow the owner.
  defp followers_visible?(viewer_id, %{user_id: owner_id}) when is_integer(viewer_id) do
    owner_id in EAnyPanel.Social.following_ids(viewer_id)
  end

  defp followers_visible?(_, _), do: false
end
