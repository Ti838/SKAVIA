-- "Talk to SKAVIA Company" gets its own chat. Before this it reused the ordinary
-- 1-to-1 chat with the Company Admin account, so when that person was also a
-- specialist the customer had booked, both were one chat. Safe to re-run.
BEGIN;

-- -----------------------------------------------------------------------------
-- 1. The marker: which participant is the company side of a desk chat
-- -----------------------------------------------------------------------------
-- No foreign key: a third path from conversations to users would break embedded
-- reads, and the marker is always one of the two participants anyway.
-- Existing chats are sorted only when the column is first added.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'conversations'
      AND column_name = 'company_desk_user_id'
  ) THEN
    RETURN;
  END IF;

  ALTER TABLE public.conversations ADD COLUMN company_desk_user_id TEXT;

  -- An existing chat becomes a desk chat only if it can have come from the
  -- button: the desk account is the second participant, the chat is newer than
  -- that account's desk role, it has no booking, project or quote, and the two
  -- never dealt with each other as customer and specialist. Anything else stays
  -- an ordinary private chat.
  WITH desk AS (
    SELECT ur.user_id, MIN(ur.assigned_at) AS since
    FROM public.user_roles ur
    JOIN public.roles r ON r.role_id = ur.role_id
    WHERE r.role_name = 'Company Admin'
       OR (r.role_name = 'Super Admin' AND EXISTS (
             SELECT 1 FROM public.admin_profiles ap
             WHERE ap.user_id = ur.user_id AND ap.is_primary_super_admin))
    GROUP BY ur.user_id
  ),
  working AS (
    SELECT sr.client_id AS customer, wp.user_id AS specialist
    FROM public.service_requests sr
    JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
    UNION
    SELECT r.submitted_by, wp.user_id
    FROM public.post_bids pb
    JOIN public.requirements r ON r.requirement_id = pb.requirement_id
    JOIN public.worker_profiles wp ON wp.worker_profile_id = pb.worker_profile_id
    UNION
    SELECT r.submitted_by, wp.user_id
    FROM public.match_results mr
    JOIN public.requirements r ON r.requirement_id = mr.requirement_id
    JOIN public.worker_profiles wp ON wp.worker_profile_id = mr.worker_profile_id
    UNION
    SELECT p.client_id, wp.user_id
    FROM public.projects p
    JOIN public.teams t ON t.project_id = p.project_id
    JOIN public.team_members tm ON tm.team_id = t.team_id
    JOIN public.worker_profiles wp ON wp.worker_profile_id = tm.worker_profile_id
  ),
  candidates AS (
    SELECT DISTINCT ON (c.participant_one) c.conversation_id, c.participant_two
    FROM public.conversations c
    JOIN desk d ON d.user_id = c.participant_two AND c.created_at >= d.since
    WHERE c.project_id IS NULL
      AND c.service_request_id IS NULL
      AND c.participant_one <> c.participant_two
      AND NOT EXISTS (SELECT 1 FROM desk o WHERE o.user_id = c.participant_one)
      AND NOT EXISTS (SELECT 1 FROM public.booking_quotes q WHERE q.conversation_id = c.conversation_id)
      AND NOT EXISTS (SELECT 1 FROM public.messages m
                      WHERE m.conversation_id = c.conversation_id AND m.quote_id IS NOT NULL)
      AND NOT EXISTS (SELECT 1 FROM working w
                      WHERE (w.customer = c.participant_one AND w.specialist = c.participant_two)
                         OR (w.customer = c.participant_two AND w.specialist = c.participant_one))
    ORDER BY c.participant_one, c.last_message_at DESC
  )
  UPDATE public.conversations c
  SET company_desk_user_id = x.participant_two
  FROM candidates x
  WHERE c.conversation_id = x.conversation_id;
END $$;

ALTER TABLE public.conversations DROP CONSTRAINT IF EXISTS conversations_company_desk_shape;
ALTER TABLE public.conversations ADD CONSTRAINT conversations_company_desk_shape CHECK (
  company_desk_user_id IS NULL OR (
    project_id IS NULL
    AND service_request_id IS NULL
    AND participant_one <> participant_two
    AND company_desk_user_id IN (participant_one, participant_two)
  )
);

-- One ordinary direct chat per pair, as before; desk chats are counted apart.
DROP INDEX IF EXISTS public.uq_conversations_direct_pair;
CREATE UNIQUE INDEX uq_conversations_direct_pair
  ON public.conversations (
    LEAST(participant_one, participant_two),
    GREATEST(participant_one, participant_two)
  )
  WHERE project_id IS NULL
    AND participant_one IS NOT NULL
    AND participant_two IS NOT NULL
    AND company_desk_user_id IS NULL;

-- One desk chat per user (the participant who is not the company side).
CREATE UNIQUE INDEX IF NOT EXISTS uq_conversations_company_desk_user
  ON public.conversations (
    (CASE WHEN participant_one = company_desk_user_id THEN participant_two ELSE participant_one END)
  )
  WHERE company_desk_user_id IS NOT NULL;

-- -----------------------------------------------------------------------------
-- 2. Only the database itself may mark or re-point a desk chat
-- -----------------------------------------------------------------------------
-- SECURITY INVOKER on purpose: current_user must be the caller's role.
CREATE OR REPLACE FUNCTION public.fn_protect_company_desk_marker()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = pg_catalog, public
AS $$
BEGIN
  IF current_user NOT IN ('anon', 'authenticated') THEN
    RETURN NEW;
  END IF;
  IF TG_OP = 'INSERT' THEN
    IF NEW.company_desk_user_id IS NOT NULL THEN
      RAISE EXCEPTION 'Company desk chats are opened by SKAVIA only.' USING ERRCODE = '42501';
    END IF;
  ELSIF NEW.company_desk_user_id IS DISTINCT FROM OLD.company_desk_user_id
     OR (OLD.company_desk_user_id IS NOT NULL AND (
          NEW.participant_one IS DISTINCT FROM OLD.participant_one
          OR NEW.participant_two IS DISTINCT FROM OLD.participant_two
          OR NEW.service_request_id IS DISTINCT FROM OLD.service_request_id
          OR NEW.project_id IS DISTINCT FROM OLD.project_id)) THEN
    RAISE EXCEPTION 'Company desk chats cannot be changed.' USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_protect_company_desk_marker() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_protect_company_desk_marker ON public.conversations;
CREATE TRIGGER trg_protect_company_desk_marker
  BEFORE INSERT OR UPDATE ON public.conversations
  FOR EACH ROW EXECUTE FUNCTION public.fn_protect_company_desk_marker();

-- -----------------------------------------------------------------------------
-- 3. Installed app versions that do not know the marker
-- -----------------------------------------------------------------------------
-- They take the pair's chat with the newest last_message_at. A desk chat is
-- therefore always dated just before the same pair's ordinary chat, so booking
-- messages do not land in it. Newer apps and the portal order desk chats by
-- their newest message instead.
CREATE OR REPLACE FUNCTION public.fn_order_company_desk_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_ordinary TIMESTAMPTZ;
BEGIN
  SELECT c.last_message_at INTO v_ordinary
  FROM public.conversations c
  WHERE c.project_id IS NULL
    AND c.company_desk_user_id IS NULL
    AND LEAST(c.participant_one, c.participant_two) = LEAST(NEW.participant_one, NEW.participant_two)
    AND GREATEST(c.participant_one, c.participant_two) = GREATEST(NEW.participant_one, NEW.participant_two);
  IF v_ordinary IS NOT NULL THEN
    NEW.last_message_at := LEAST(NEW.last_message_at, v_ordinary - INTERVAL '1 microsecond');
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_order_company_desk_chat() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_order_company_desk_chat ON public.conversations;
CREATE TRIGGER trg_order_company_desk_chat
  BEFORE INSERT OR UPDATE OF last_message_at, company_desk_user_id ON public.conversations
  FOR EACH ROW WHEN (NEW.company_desk_user_id IS NOT NULL)
  EXECUTE FUNCTION public.fn_order_company_desk_chat();

-- An ordinary chat opened after the desk chat moves the desk chat behind it.
CREATE OR REPLACE FUNCTION public.fn_reorder_desk_behind_new_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  UPDATE public.conversations c
  SET last_message_at = c.last_message_at
  WHERE c.company_desk_user_id IS NOT NULL
    AND LEAST(c.participant_one, c.participant_two) = LEAST(NEW.participant_one, NEW.participant_two)
    AND GREATEST(c.participant_one, c.participant_two) = GREATEST(NEW.participant_one, NEW.participant_two);
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_reorder_desk_behind_new_chat() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_reorder_desk_behind_new_chat ON public.conversations;
CREATE TRIGGER trg_reorder_desk_behind_new_chat
  AFTER INSERT ON public.conversations
  FOR EACH ROW WHEN (NEW.company_desk_user_id IS NULL AND NEW.project_id IS NULL)
  EXECUTE FUNCTION public.fn_reorder_desk_behind_new_chat();

-- A price quote belongs to its booking. An older app can send the desk chat's
-- id with one; the quote and its message then go to the booking's own chat.
CREATE OR REPLACE FUNCTION public.fn_keep_quote_out_of_desk_chat()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_client TEXT;
  v_specialist TEXT;
  v_conv UUID;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.conversations c
    WHERE c.conversation_id = NEW.conversation_id AND c.company_desk_user_id IS NOT NULL
  ) THEN
    RETURN NEW;
  END IF;

  SELECT sr.client_id, wp.user_id INTO v_client, v_specialist
  FROM public.service_requests sr
  JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
  WHERE sr.service_request_id = NEW.service_request_id;

  SELECT c.conversation_id INTO v_conv
  FROM public.conversations c
  WHERE c.company_desk_user_id IS NULL
    AND c.project_id IS NULL
    AND (c.service_request_id = NEW.service_request_id
         OR (LEAST(c.participant_one, c.participant_two) = LEAST(v_client, v_specialist)
             AND GREATEST(c.participant_one, c.participant_two) = GREATEST(v_client, v_specialist)))
  ORDER BY (c.service_request_id = NEW.service_request_id) DESC NULLS LAST
  LIMIT 1;

  IF v_conv IS NULL THEN
    INSERT INTO public.conversations (service_request_id, participant_one, participant_two)
    VALUES (NEW.service_request_id, v_client, v_specialist)
    RETURNING conversation_id INTO v_conv;
  END IF;

  NEW.conversation_id := v_conv;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_keep_quote_out_of_desk_chat() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_keep_quote_out_of_desk_chat ON public.booking_quotes;
CREATE TRIGGER trg_keep_quote_out_of_desk_chat
  BEFORE INSERT OR UPDATE OF conversation_id ON public.booking_quotes
  FOR EACH ROW EXECUTE FUNCTION public.fn_keep_quote_out_of_desk_chat();

CREATE OR REPLACE FUNCTION public.fn_route_quote_message()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.conversations c
    WHERE c.conversation_id = NEW.conversation_id AND c.company_desk_user_id IS NOT NULL
  ) THEN
    SELECT COALESCE(q.conversation_id, NEW.conversation_id) INTO NEW.conversation_id
    FROM public.booking_quotes q
    WHERE q.quote_id = NEW.quote_id;
  END IF;
  RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_route_quote_message() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_route_quote_message ON public.messages;
CREATE TRIGGER trg_route_quote_message
  BEFORE INSERT ON public.messages
  FOR EACH ROW WHEN (NEW.quote_id IS NOT NULL)
  EXECUTE FUNCTION public.fn_route_quote_message();

-- -----------------------------------------------------------------------------
-- 4. The button: find or create the caller's own desk chat
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.open_company_desk_conversation()
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_company_uid TEXT;
  v_conv RECORD;
  v_conv_id UUID;
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

  PERFORM pg_advisory_xact_lock(hashtextextended('company-desk:' || v_uid, 0));

  SELECT c.conversation_id, c.company_desk_user_id INTO v_conv
  FROM public.conversations c
  WHERE c.company_desk_user_id IS NOT NULL
    AND c.company_desk_user_id <> v_uid
    AND v_uid IN (c.participant_one, c.participant_two);

  -- Keep the chat where it is while its company account still holds the role.
  IF v_conv.conversation_id IS NOT NULL AND EXISTS (
    SELECT 1 FROM public.users u
    WHERE u.user_id = v_conv.company_desk_user_id
      AND u.account_status = 'active'
      AND (
        EXISTS (SELECT 1 FROM public.user_roles ur
                JOIN public.roles r ON r.role_id = ur.role_id
                WHERE ur.user_id = u.user_id AND r.role_name = 'Company Admin')
        OR EXISTS (SELECT 1 FROM public.admin_profiles ap
                   WHERE ap.user_id = u.user_id AND ap.is_primary_super_admin)
      )
  ) THEN
    RETURN jsonb_build_object(
      'success', true,
      'conversation_id', v_conv.conversation_id,
      'company_user_id', v_conv.company_desk_user_id,
      'company_name', 'SKAVIA Company'
    );
  END IF;

  -- Prefer an active Company Admin other than the caller
  SELECT ur.user_id INTO v_company_uid
  FROM public.user_roles ur
  JOIN public.roles r ON r.role_id = ur.role_id
  JOIN public.users u ON u.user_id = ur.user_id
  WHERE r.role_name = 'Company Admin'
    AND u.account_status = 'active'
    AND ur.user_id <> v_uid
  ORDER BY ur.assigned_at ASC
  LIMIT 1;

  -- Fallback to primary Super Admin
  IF v_company_uid IS NULL THEN
    SELECT ap.user_id INTO v_company_uid
    FROM public.admin_profiles ap
    JOIN public.users u ON u.user_id = ap.user_id
    WHERE ap.is_primary_super_admin = true
      AND u.account_status = 'active'
      AND ap.user_id <> v_uid
    LIMIT 1;
  END IF;

  IF v_company_uid IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'SKAVIA Company Desk is currently unavailable.');
  END IF;

  IF v_conv.conversation_id IS NOT NULL THEN
    -- Hand the chat, with its history, to the current company account.
    UPDATE public.conversations c
    SET participant_one = CASE WHEN c.participant_one = c.company_desk_user_id THEN v_company_uid ELSE c.participant_one END,
        participant_two = CASE WHEN c.participant_two = c.company_desk_user_id THEN v_company_uid ELSE c.participant_two END,
        company_desk_user_id = v_company_uid
    WHERE c.conversation_id = v_conv.conversation_id;
    v_conv_id := v_conv.conversation_id;
  ELSE
    INSERT INTO public.conversations (
      participant_one, participant_two, company_desk_user_id, last_message_at, created_at
    ) VALUES (v_uid, v_company_uid, v_company_uid, NOW(), NOW())
    RETURNING conversation_id INTO v_conv_id;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'conversation_id', v_conv_id,
    'company_user_id', v_company_uid,
    'company_name', 'SKAVIA Company'
  );
END;
$$;
REVOKE ALL ON FUNCTION public.open_company_desk_conversation() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.open_company_desk_conversation() TO authenticated;

-- -----------------------------------------------------------------------------
-- 5. Everything that finds an ordinary chat by its two people skips desk chats
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_booking_request(
  p_worker_profile_id UUID,
  p_scheduled_at TIMESTAMPTZ,
  p_address TEXT,
  p_notes TEXT DEFAULT NULL,
  p_requirement_id UUID DEFAULT NULL,
  p_branch_id UUID DEFAULT NULL,
  p_estimated_price NUMERIC DEFAULT NULL,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_worker RECORD;
  v_existing RECORD;
  v_resolved_branch UUID;
  v_sr_id UUID;
  v_conv_id UUID;
  v_clean_addr TEXT := trim(COALESCE(p_address, ''));
  v_clean_notes TEXT := trim(COALESCE(p_notes, ''));
  v_idem TEXT := NULLIF(trim(COALESCE(p_idempotency_key, '')), '');
  v_est NUMERIC(10, 2) := CASE WHEN p_estimated_price IS NOT NULL AND p_estimated_price > 0 THEN ROUND(p_estimated_price, 2) ELSE NULL END;
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

  IF p_worker_profile_id IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'A verified specialist is required.');
  END IF;

  IF v_clean_addr = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Service address is required.');
  END IF;

  IF p_scheduled_at IS NULL THEN
    RETURN jsonb_build_object('success', false, 'error', 'Schedule date and time are required.');
  END IF;

  SELECT wp.worker_profile_id, wp.user_id, wp.branch_id, wp.verification_status
  INTO v_worker
  FROM public.worker_profiles wp
  WHERE wp.worker_profile_id = p_worker_profile_id;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Selected specialist profile not found.');
  END IF;

  IF v_worker.user_id = v_uid THEN
    RETURN jsonb_build_object('success', false, 'error', 'You cannot book your own specialist profile.');
  END IF;

  IF v_idem IS NOT NULL THEN
    SELECT sr.service_request_id, sr.branch_id INTO v_existing
    FROM public.service_requests sr
    WHERE sr.client_id = v_uid AND sr.client_idempotency_key = v_idem;
    IF FOUND THEN
      SELECT c.conversation_id INTO v_conv_id
      FROM public.conversations c
      WHERE c.project_id IS NULL
        AND c.company_desk_user_id IS NULL
        AND LEAST(c.participant_one, c.participant_two) = LEAST(v_uid, v_worker.user_id)
        AND GREATEST(c.participant_one, c.participant_two) = GREATEST(v_uid, v_worker.user_id)
      ORDER BY c.last_message_at DESC
      LIMIT 1;
      RETURN jsonb_build_object(
        'success', true,
        'idempotent', true,
        'service_request_id', v_existing.service_request_id,
        'branch_id', v_existing.branch_id,
        'worker_user_id', v_worker.user_id,
        'conversation_id', v_conv_id
      );
    END IF;
  END IF;

  -- One unanswered request per specialist and time slot. Sending it again (a
  -- double tap, or a retry after a slow connection) returns the first one.
  PERFORM pg_advisory_xact_lock(hashtextextended(v_uid || ':' || p_worker_profile_id::text, 0));

  SELECT sr.service_request_id, sr.branch_id INTO v_existing
  FROM public.service_requests sr
  WHERE sr.client_id = v_uid
    AND sr.worker_profile_id = p_worker_profile_id
    AND sr.requirement_id IS NOT DISTINCT FROM p_requirement_id
    AND sr.status = 'Requested'
    AND sr.negotiation_status = 'PendingWorkerQuote'
    AND sr.scheduled_at BETWEEN p_scheduled_at - INTERVAL '2 hours' AND p_scheduled_at + INTERVAL '2 hours'
  ORDER BY sr.created_at
  LIMIT 1;
  IF FOUND THEN
    SELECT c.conversation_id INTO v_conv_id
    FROM public.conversations c
    WHERE c.project_id IS NULL
      AND c.company_desk_user_id IS NULL
      AND LEAST(c.participant_one, c.participant_two) = LEAST(v_uid, v_worker.user_id)
      AND GREATEST(c.participant_one, c.participant_two) = GREATEST(v_uid, v_worker.user_id)
    LIMIT 1;
    RETURN jsonb_build_object(
      'success', true,
      'idempotent', true,
      'duplicate', true,
      'service_request_id', v_existing.service_request_id,
      'branch_id', v_existing.branch_id,
      'worker_user_id', v_worker.user_id,
      'conversation_id', v_conv_id
    );
  END IF;

  IF p_branch_id IS NOT NULL THEN
    IF v_worker.branch_id IS NOT NULL AND p_branch_id <> v_worker.branch_id THEN
      RETURN jsonb_build_object('success', false, 'error', 'Selected branch does not match the specialist branch.');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM public.branches b WHERE b.branch_id = p_branch_id) THEN
      RETURN jsonb_build_object('success', false, 'error', 'Selected branch does not exist.');
    END IF;
    v_resolved_branch := p_branch_id;
  ELSE
    v_resolved_branch := v_worker.branch_id;
  END IF;

  IF v_resolved_branch IS NULL THEN
    SELECT b.branch_id INTO v_resolved_branch
    FROM public.branches b
    ORDER BY b.created_at ASC
    LIMIT 1;
  END IF;

  INSERT INTO public.service_requests (
    requirement_id,
    client_id,
    worker_profile_id,
    branch_id,
    status,
    payment_status,
    escrow_status,
    negotiation_status,
    scheduled_at,
    estimated_price,
    agreed_price,
    service_notes,
    client_idempotency_key
  ) VALUES (
    p_requirement_id,
    v_uid,
    p_worker_profile_id,
    v_resolved_branch,
    'Requested',
    'Unpaid',
    'None',
    'PendingWorkerQuote',
    p_scheduled_at,
    v_est,
    0,
    'Addr:' || v_clean_addr || CASE WHEN v_clean_notes <> '' THEN ' | Notes:' || v_clean_notes ELSE '' END,
    v_idem
  )
  RETURNING service_request_id INTO v_sr_id;

  -- Reuse the single canonical 1-to-1 conversation for this user pair
  SELECT c.conversation_id INTO v_conv_id
  FROM public.conversations c
  WHERE c.project_id IS NULL
    AND c.company_desk_user_id IS NULL
    AND LEAST(c.participant_one, c.participant_two) = LEAST(v_uid, v_worker.user_id)
    AND GREATEST(c.participant_one, c.participant_two) = GREATEST(v_uid, v_worker.user_id)
  LIMIT 1;

  IF v_conv_id IS NULL THEN
    INSERT INTO public.conversations (
      service_request_id,
      participant_one,
      participant_two,
      last_message_at,
      created_at
    ) VALUES (
      v_sr_id,
      v_uid,
      v_worker.user_id,
      NOW(),
      NOW()
    )
    RETURNING conversation_id INTO v_conv_id;
  ELSE
    UPDATE public.conversations
    SET service_request_id = v_sr_id,
        last_message_at = NOW()
    WHERE conversation_id = v_conv_id;
  END IF;

  INSERT INTO public.notifications (user_id, title, body, type, reference_id)
  VALUES (
    v_worker.user_id,
    'New Booking Request',
    'A customer sent a booking request. Open chat to discuss scope and submit your price proposal.',
    'booking_requested',
    v_sr_id
  );

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
  VALUES (
    v_uid,
    'booking.created',
    'service_request',
    v_sr_id,
    jsonb_build_object('worker_profile_id', p_worker_profile_id, 'branch_id', v_resolved_branch, 'estimated_price', v_est)
  );

  RETURN jsonb_build_object(
    'success', true,
    'idempotent', false,
    'service_request_id', v_sr_id,
    'branch_id', v_resolved_branch,
    'worker_user_id', v_worker.user_id,
    'conversation_id', v_conv_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.create_booking_request(UUID, TIMESTAMPTZ, TEXT, TEXT, UUID, UUID, NUMERIC, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_booking_request(UUID, TIMESTAMPTZ, TEXT, TEXT, UUID, UUID, NUMERIC, TEXT) TO authenticated;

CREATE OR REPLACE FUNCTION public.fn_sync_requirement_with_booking()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_worker_uid TEXT;
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- A booking made from a proposal opens in the chat the pair already has.
        IF NEW.negotiation_status IS DISTINCT FROM 'PendingWorkerQuote' THEN
            SELECT user_id INTO v_worker_uid FROM public.worker_profiles
            WHERE worker_profile_id = NEW.worker_profile_id;
            UPDATE public.conversations
            SET service_request_id = NEW.service_request_id
            WHERE project_id IS NULL
              AND company_desk_user_id IS NULL
              AND LEAST(participant_one, participant_two) = LEAST(NEW.client_id, v_worker_uid)
              AND GREATEST(participant_one, participant_two) = GREATEST(NEW.client_id, v_worker_uid);
        END IF;
        RETURN NEW;
    END IF;

    IF NEW.requirement_id IS NULL OR NEW.status IS NOT DISTINCT FROM OLD.status THEN
        RETURN NEW;
    END IF;

    IF NEW.status IN ('Accepted', 'In Progress') THEN
        UPDATE public.requirements SET status = 'Assigned', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status = 'Open';
    ELSIF NEW.status = 'Completed' THEN
        UPDATE public.requirements SET status = 'Completed', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status IN ('Open', 'Assigned', 'In Progress');
    ELSIF NEW.status IN ('Rejected', 'Cancelled', 'Canceled')
          AND NOT EXISTS (
              SELECT 1 FROM public.service_requests sr
              WHERE sr.requirement_id = NEW.requirement_id
                AND sr.service_request_id <> NEW.service_request_id
                AND sr.status NOT IN ('Rejected', 'Cancelled', 'Canceled')
          ) THEN
        UPDATE public.requirements SET status = 'Open', updated_at = NOW()
        WHERE requirement_id = NEW.requirement_id AND status = 'Assigned';
        IF FOUND THEN
            UPDATE public.post_bids SET status = 'Withdrawn', updated_at = NOW()
            WHERE requirement_id = NEW.requirement_id AND service_request_id = NEW.service_request_id;
            -- These were closed only because another proposal was taken.
            UPDATE public.post_bids SET status = 'Submitted', updated_at = NOW()
            WHERE requirement_id = NEW.requirement_id AND status = 'Declined';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_sync_requirement_with_booking() FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.can_users_converse(
  p_uid_a TEXT,
  p_uid_b TEXT,
  p_service_request_id UUID DEFAULT NULL,
  p_project_id UUID DEFAULT NULL
)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
  SELECT (
    p_uid_a IS NOT NULL
    AND p_uid_b IS NOT NULL
    AND p_uid_a <> ''
    AND p_uid_b <> ''
    AND p_uid_a <> p_uid_b
    AND (
      public.skavia_uid() IN (p_uid_a, p_uid_b)
      OR COALESCE(auth.role(), '') = 'service_role'
      OR public.is_skavia_admin()
    )
  ) AND (
    (p_service_request_id IS NOT NULL AND EXISTS (
      SELECT 1
      FROM public.service_requests AS sr
      JOIN public.worker_profiles AS wp ON wp.worker_profile_id = sr.worker_profile_id
      WHERE sr.service_request_id = p_service_request_id
        AND ((sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
          OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a))
    ))
    OR (p_project_id IS NOT NULL AND (
      EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE p.project_id = p_project_id
          AND p.client_id = p_uid_a AND wp.user_id = p_uid_b
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE p.project_id = p_project_id
          AND p.client_id = p_uid_b AND wp.user_id = p_uid_a
      )
      OR (
        EXISTS (
          SELECT 1 FROM public.teams AS t
          JOIN public.team_members AS tm ON tm.team_id = t.team_id
          JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
          WHERE t.project_id = p_project_id AND wp.user_id = p_uid_a
        )
        AND EXISTS (
          SELECT 1 FROM public.teams AS t
          JOIN public.team_members AS tm ON tm.team_id = t.team_id
          JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
          WHERE t.project_id = p_project_id AND wp.user_id = p_uid_b
        )
      )
    ))
    OR (p_service_request_id IS NULL AND p_project_id IS NULL AND (
      EXISTS (
        SELECT 1
        FROM public.service_requests AS sr
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = sr.worker_profile_id
        WHERE (sr.client_id = p_uid_a AND wp.user_id = p_uid_b)
           OR (sr.client_id = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.post_bids AS pb
        JOIN public.requirements AS r ON r.requirement_id = pb.requirement_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = pb.worker_profile_id
        WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
           OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.match_results AS mr
        JOIN public.requirements AS r ON r.requirement_id = mr.requirement_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = mr.worker_profile_id
        WHERE (r.submitted_by = p_uid_a AND wp.user_id = p_uid_b)
           OR (r.submitted_by = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1
        FROM public.projects AS p
        JOIN public.teams AS t ON t.project_id = p.project_id
        JOIN public.team_members AS tm ON tm.team_id = t.team_id
        JOIN public.worker_profiles AS wp ON wp.worker_profile_id = tm.worker_profile_id
        WHERE (p.client_id = p_uid_a AND wp.user_id = p_uid_b)
           OR (p.client_id = p_uid_b AND wp.user_id = p_uid_a)
      )
      OR EXISTS (
        SELECT 1 FROM public.conversations AS c
        WHERE c.company_desk_user_id IS NULL
          AND ((c.participant_one = p_uid_a AND c.participant_two = p_uid_b)
            OR (c.participant_one = p_uid_b AND c.participant_two = p_uid_a))
      )
    ))
  )
$$;

REVOKE ALL ON FUNCTION public.can_users_converse(TEXT, TEXT, UUID, UUID) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.can_users_converse(TEXT, TEXT, UUID, UUID) TO authenticated, service_role;

COMMIT;
