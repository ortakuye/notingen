# Expense management (Masraf)

**Owner:** docs/ + future `lib/e_any_panel/expenses/`  
**DOX:** this file · detail TR: `briefs/NOTINGEN-MASRAF-HAKEDIS-v1.0.md` · ROADMAP X16–X18 / Faz 5+9  
**Status:** Spec accepted — **not implemented in app code yet**

## Placement

No sixth primary tab. Entry: **＋ → Masraf / Fiş fotoğrafı**; per workspace: Masraflar · Hakediş.

## Intake

Camera · gallery · file/PDF · share sheet · manual · MCP · Later: WhatsApp connector, email.  
Pipeline: OCR+AI → parse → dedupe → expense card (draft/pending) → human edit/approve.  
Never invent unread fields; flag uncertain; support multi-line VAT; keep original + content hash.

## Lifecycle (status)

Draft → Document read → Awaiting check → Saved → Awaiting approval → Approved / Rejected → Sent to customer → Invoiced → Partially collected → Collected → Closed.  
Approval, invoicing, and collection are separate fields. Audit: who/when.

## Linked model

Customer → Project → Activity → Time → Fee → Expenses → Hakediş → Invoice → Collection.  
Reports + Excel/PDF + bulk attachment download (Faz 5/9).

## MCP (planned)

`expense_create` · `expense_upload` · `expense_list` · `expense_update` · `expense_report` · `expense_submit_for_approval` — idempotent; scoped write/expense.
