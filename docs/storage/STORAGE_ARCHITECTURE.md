# SKAVIA Storage & File Metadata Architecture

## Supabase Storage Buckets (`20261204000014_storage_buckets_and_policies.sql`)
| Bucket | Visibility | Purpose |
| :--- | :--- | :--- |
| `user-profiles` | Private | Avatars, worker KYC & identity uploads (3 Super Admin images migrated & verified) |
| `organization-assets` | Private | Business client & organization documents |
| `project-files` | Private | Customer requirement photos, deliverables & project assets |
| `message-attachments` | Private | Scoped chat attachments per conversation |
| `system-assets` | Public Read | Static branding & verified platform assets |
| `app-releases` | Private | Signed Android APKs (`arm64-v8a`, `armeabi-v7a`, universal — 3 live binaries stored) |
| `verification-documents` | Private | Worker NID and certification documents reviewed via time-limited signed URLs |

## Ownership Tracking (`public.file_metadata`)
Added in Migration 17 and wired into `RemoteStorageDataSource.uploadFileDetailed()`: records `owner_user_id`, `bucket_id`, `object_path`, `mime_type`, `file_size_bytes`, `entity_type`, `entity_id`, and `is_private` with owner-scoped RLS.
