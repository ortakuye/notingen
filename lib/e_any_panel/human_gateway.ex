defmodule EAnyPanel.HumanGateway do
  @moduledoc """
  Reserved extension points for the future Universal Human Gateway.

  **Do not implement gateways here yet.** Current priority is NOTINGEN
  `vault_request` / Onaylar. This module only reserves:

  - Human Action Protocol statuses (compatible with vault_request statuses)
  - Planned MCP tool name families
  - Capability ids that map onto Card/Capability without new tables today

  Roadmap: `docs/roadmap/universal-human-gateway.md`

  Builds on: Cards + Capability, vault_request approval, MCP gateway,
  Audit, Onaylar / Control Center (`/admin/approvals`).
  """

  @protocol_statuses ~w(
    created pending approved denied authorized in_progress completed
    failed expired cancelled revoked used
  )

  @capability_ids ~w(
    human_action approval authentication authorization decision
    credential_request payment signature physical_action expert_review
    access_request verification recovery delegation
  )

  @mcp_tool_families %{
    human: ~w(
      human.request_approval human.request_information human.request_decision
      human.request_authentication human.request_signature human.request_payment
      human.request_physical_action human.request_expert_review
      human.request_verification human.request_recovery human.request_status
      human.cancel_request
    ),
    access: ~w(
      access.request_ssh access.request_rdp access.request_browser
      access.request_database access.request_device access.request_api
      access.request_temporary_permission access.status access.revoke
    ),
    vault: ~w(
      vault.request_save vault.request_credential_use
      vault.request_rotation vault.request_provider
    ),
    agent: ~w(
      agent.suspend agent.resume agent.handover agent.delegate
      agent.stop agent.status agent.request_budget
    )
  }

  def protocol_statuses, do: @protocol_statuses
  def reserved_capability_ids, do: @capability_ids
  def mcp_tool_families, do: @mcp_tool_families

  @doc "Map legacy vault_request status onto Human Action Protocol naming."
  def normalize_status("pending"), do: "pending"
  def normalize_status("denied"), do: "denied"
  def normalize_status(other) when is_binary(other), do: other
end
