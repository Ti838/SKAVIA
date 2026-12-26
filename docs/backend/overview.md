# Backend overview

The backend is the Supabase project plus the server API in `admin-web`.

## Edge functions (`supabase/functions/`)

| Function | Caller | Purpose |
| --- | --- | --- |
| `create-sslcommerz-session` | App, signed in | Creates one pending payment and opens SSLCommerz. The server sets the price and the split |
| `verify-sslcommerz-ipn` | SSLCommerz | Confirms the payment with SSLCommerz, then settles it once |
| `send-push-notification` | Database trigger or service role | Sends a push message to a person's devices |
| `sync-firebase-auth` | App, signed in | Links the Firebase account to the database user |
| `analyze-requirement` | App, signed in | Suggests a category and skills. Falls back to rules when no AI provider answers |

Supabase's own token check is off for these functions (`verify_jwt = false`) because people sign in with Firebase. Each function checks its caller itself.

## Database functions the app calls

These are the functions a signed-in person may execute. Each one checks that the caller owns or takes part in the record.

| Function | Arguments |
| --- | --- |
| `accept_requirement_bid` | `p_bid_id uuid` |
| `add_project_team_member` | `p_project_id uuid, p_worker_profile_id uuid, p_role_in_team varchar, p_is_team_leader boolean` |
| `approve_and_release_project_milestone` | `p_milestone_id uuid` |
| `calculate_profile_completion` | `p_user_id text` |
| `can_users_converse` | `p_uid_a text, p_uid_b text, p_service_request_id uuid, p_project_id uuid` |
| `check_feature_eligibility` | `p_user_id text, p_feature_name text` |
| `complete_user_onboarding` | `p_role_mode varchar, p_full_name text, p_phone text, p_location text, p_company_name text, p_trade_license text` |
| `complete_user_onboarding_for_app` | `p_role_mode varchar, p_full_name text, p_phone text` |
| `confirm_cash_on_completion_booking` | `p_service_request_id uuid` |
| `create_booking_request` | `p_worker_profile_id uuid, p_scheduled_at timestamptz, p_address text, p_notes text, p_requirement_id uuid, p_branch_id uuid, p_estimated_price numeric, p_idempotency_key text` |
| `create_project_with_team` | `p_title text, p_description text, p_branch_id uuid, p_budget numeric, p_deadline date, p_requirement_id uuid, p_organization_id uuid, p_team_name text` |
| `get_client_job_otp` | `p_service_request_id uuid` |
| `get_my_policy_consent_history` | none |
| `get_my_private_profile` | none |
| `get_service_request_contact_phone` | `p_service_request_id uuid` |
| `get_user_presence` | `p_user_ids text[]` |
| `get_worker_wallet_summary` | none |
| `is_conversation_blocked` | `p_conversation_id uuid` |
| `is_organization_participant` | `p_organization_id uuid, p_user_id text, p_owner_only boolean` |
| `is_project_participant` | `p_project_id uuid, p_user_id text, p_leader_or_owner_only boolean` |
| `is_skavia_admin` | none |
| `is_team_participant` | `p_team_id uuid, p_user_id text` |
| `record_policy_consent` | `p_policy_document_id uuid, p_event_type text, p_consent_source text, p_app_version text, p_idempotency_key text` |
| `record_self_account_lifecycle_event` | `p_action varchar, p_reason text` |
| `register_fcm_token` | `p_token text, p_platform text` |
| `request_booking_refund` | `p_service_request_id uuid, p_reason text` |
| `request_booking_reschedule` | `p_service_request_id uuid, p_proposed_at timestamptz, p_reason text` |
| `request_worker_payout` | `p_amount numeric, p_channel varchar, p_destination_account text` |
| `resolve_commission_rate` | `p_branch_id uuid, p_category_id uuid` |
| `respond_booking_reschedule` | `p_reschedule_id uuid, p_action text` |
| `respond_to_booking_quote` | `p_quote_id uuid, p_decision text, p_reason text` |
| `review_project_task` | `p_task_id uuid, p_decision varchar, p_revision_notes text` |
| `revoke_own_session` | `p_session_id uuid` |
| `save_requirement_matches` | `p_requirement_id uuid, p_matches jsonb` |
| `skavia_uid` | none |
| `submit_booking_quote` | `p_service_request_id uuid, p_amount_bdt numeric, p_breakdown text, p_terms text, p_conversation_id uuid, p_idempotency_key text` |
| `submit_project_milestone` | `p_milestone_id uuid, p_notes text` |
| `submit_requirement_bid` | `p_requirement_id uuid, p_proposed_price numeric, p_estimated_arrival text, p_proposal_note text` |
| `submit_task_deliverable` | `p_task_id uuid, p_submission_notes text, p_attachment_url text` |
| `submit_worker_review` | `p_worker_profile_id uuid, p_rating integer, p_comment text, p_service_request_id uuid, p_project_id uuid` |
| `transition_service_request_status` | `p_service_request_id uuid, p_new_status varchar, p_reason text` |
| `upsert_user_presence` | `p_status varchar, p_show_online_status boolean, p_show_last_seen boolean, p_device_id varchar` |
| `verify_job_otp_and_release_escrow` | `p_service_request_id uuid, p_otp text` |

Everything else in the schema is a trigger or is reserved for the server.

## Scheduled work

`skavia_purge_expired_challenges_hourly` removes expired codes and passkey challenges every hour through `pg_cron`.

## See also

[Storage](storage.md), [schema](../database/schema.md), [API reference](../api/api-reference.md), [business workflows](../architecture/business-workflows.md).
