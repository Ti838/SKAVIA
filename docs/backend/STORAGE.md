# SKAVIA Storage Architecture (`STORAGE.md`)

Media, deliverables, verification KYC files, and signed APK releases use structured domain buckets enforced by Supabase Storage RLS (`20261204000013_storage_buckets_and_policies.sql`).

---

## 1. Bucket Layout & Folder Conventions

| Bucket | Public? | Max Size | Allowed MIME Types | Structured Path Convention | Access Rule |
|---|---|---|---|---|---|
| **`user-profiles`** | `false` | 10 MB | `image/png`, `image/jpeg`, `image/webp`, `application/pdf` | `{user_id}/avatar/`, `{user_id}/cover/`, `{user_id}/verification-documents/`, `{user_id}/certificates/` | Authenticated read on `avatar`/`cover`; strict owner (`{user_id} = skavia_uid()`) or `service_role` on `verification-documents` & `certificates`; owner write/delete only |
| **`organization-assets`** | `false` | 10 MB | `image/png`, `image/jpeg`, `image/webp`, `application/pdf` | `{organization_id}/logo/`, `{organization_id}/documents/`, `{organization_id}/gallery/` | Active org members read `logo`/`gallery`; Org `Owner`/`Admin` (`organization_profiles.owner_user_id` or `organization_members`) manage uploads & private `documents` |
| **`project-files`** | `false` | 20 MB | Unrestricted (`NULL`) | `{project_id}/attachments/`, `{project_id}/deliverables/`, `{user_id}/portfolio/` | Project client & assigned team members read/upload project files; owner write/delete |
| **`message-attachments`** | `false` | 20 MB | `image/png`, `image/jpeg`, `image/webp`, `application/pdf` | `{conversation_id}/attachments/` | Strictly limited to the two participants (`conversations.participant_one` / `participant_two`) |
| **`system-assets`** | `true` | 10 MB | `image/png`, `image/jpeg`, `image/webp`, `image/svg+xml` | `branding/...`, `categories/...` | Public read; `service_role` admin write only |
| **`app-releases`** | `false` | 150 MB | `application/vnd.android.package-archive`, `application/octet-stream` | `staging/{channel}/...`, `releases/{platform}/{channel}/...` | Zero direct client access; signed upload/download URLs minted by Admin Web (`release.manage` / `/api/public/releases/[releaseId]/download`) |

---

## 2. Security & Signed-URL Access Rules

- **Sensitive Documents Stay Private:** KYC documents (`verification-documents`), trade certificates, organization legal documents, project deliverables, chat attachments, and APK binaries reside in `public = false` buckets.
- **Short-Lived Signed URLs:**
  - Admin KYC inspection (`GET /api/admin/verifications/[id]/document`) audits every view and issues a **60-second** signed URL.
  - Public verified APK downloads (`GET /api/public/releases/[releaseId]/download`) issue a **600-second** signed URL only for `status = 'published'` releases.
- **Collision-Resistant Keys:** All uploads use UID/entity-prefixed subdirectories plus timestamp/UUID filenames and enforce client-side + bucket-level size/MIME validation.
