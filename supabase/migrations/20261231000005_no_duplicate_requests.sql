-- Stops the same booking request being created again. Safe to re-run.
BEGIN;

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

COMMIT;
