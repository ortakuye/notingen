# SAP integration roadmap

**Owner:** docs · DOX → `ERP_INTEGRATIONS.md` · ROADMAP Faz 11  
**Status:** Prep only — **do not execute against real SAP in this phase**

## First target

SAP FI expense posting (after NOTINGEN expense module exists).

## Planned domains (evaluate official BAPI / RFC / OData later)

Company codes · cost centers · profit centers · internal orders · WBS · G/L accounts · tax codes · vendors · customers · employee expenses · accounting docs · attachments · payment/collection status · SAP workflow approvals.  
ECC and S/4HANA both in scope for design; pick APIs after customer landscape review.

## Traceability

NOTINGEN expense id ↔ SAP document (company code + doc number + fiscal year).

## Non-goals now

Live postings, invented RFC names, storing SAP passwords in AI context.
