# SKAVIA — Department Management Audit

**Critical Architectural Distinction:**
SKAVIA's `public.branches` table (`20261204000003_branches_and_service_catalog.sql:6-14`, `supabase/seed.sql:23-35`) models the **8 external marketplace service verticals** (`HOME`, `TECH`, `AGRI`, `LOGI`, `DIGI`, `BIZ`, `CONS`, `EVNT`), managed via `/branches` (`BranchesScreen.tsx`) and `/api/admin/branches*`.

## 1. Department Management Classification Matrix

| Capability | Classification | Observed Evidence |
|---|---|---|
| **External Marketplace Service Branches (8 Verticals)** | **IMPLEMENTED AND VERIFIED** | `public.branches`, `/branches`, `GET/POST /api/admin/branches`, `PATCH /api/admin/branches/[id]`, `admin_branch_assignments`. Note `assign_branch_manager` assigns a `Branch Manager` to `branches.manager_id`. |
| **Internal Corporate Departments (`HR`, `Finance`, `Customer Support`, `Operations`, `Technical Support`, `Branch Operations`)** | **NOT IMPLEMENTED** | Zero `departments` / `organizational_units` tables, zero department-scoped RBAC columns, zero department lead assignments, and zero `/departments` or department management UI/APIs. |
| **Assign Internal Staff or Dept Admins to Departments** | **NOT IMPLEMENTED** | Requires approved creation of internal `departments` and `staff_profiles` schemas + delegation permissions. |
