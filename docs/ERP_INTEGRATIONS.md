# ERP integrations (adapter architecture)

**Owner:** docs (prep only) · ROADMAP Faz 11  
**Status:** Architecture / roadmap — **no live ERP calls, no assumed endpoints**

```text
ERPIntegration
├── SAPAdapter      (see SAP_INTEGRATION.md)
├── LRPAdapter      (see LRP_INTEGRATION.md — İlker’s ERP, not a third-party brand)
└── FutureERPAdapter
```

## Shared capabilities

Connection check · master-data mapping · validation · draft create · document post · status query · attachment transfer · errors · retry · reconciliation · audit trail.

## Rules

- Per workspace: which ERP is active; which system is SSOT for posted docs.
- Never double-post same expense to SAP and LRP.
- Never post unapproved records.
- NOTINGEN holds intake + approval; ERP holds formal books after post.
- Traceability: store company code / document number / fiscal year (SAP) or LRP equivalents after real API discovery.
