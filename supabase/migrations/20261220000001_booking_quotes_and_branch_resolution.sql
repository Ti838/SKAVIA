-- SKAVIA: Booking -> Chat -> Structured Price Negotiation -> Mutual Agreement -> Payment
-- Preserves fn_protect_service_request_privileged_fields, SSLCommerz server verification, and 2010/2020/4010 ledger.

BEGIN;

-- 1. Extend service_requests with non-authoritative estimate, negotiation status & agreement snapshot
ALTER TABLE public.service_requests
  ADD COLUMN IF NOT EXISTS estimated_price NUMERIC(10, 2) CHECK (estimated_price IS NULL OR estimated_price >= 0),
  ADD COLUMN IF NOT EXISTS agreed_price_accepted_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS agreed_price_accepted_by TEXT,
  ADD COLUMN IF NOT EXISTS accepted_quote_id UUID,
  ADD COLUMN IF NOT EXISTS negotiation_status VARCHAR(40) NOT NULL DEFAULT 'None'
    CHECK (negotiation_status IN ('None', 'PendingWorkerQuote', 'AwaitingCustomerAcceptance', 'CounteredByCustomer', 'Agreed', 'Rejected')),
  ADD COLUMN IF NOT EXISTS client_idempotency_key VARCHAR(128);

CREATE UNIQUE INDEX IF NOT EXISTS uq_service_requests_client_idempotency
  ON public.service_requests (client_id, client_idempotency_key)
  WHERE client_idempotency_key IS NOT NULL;

-- 2. Immutable quote & counter-offer history table
CREATE TABLE IF NOT EXISTS public.booking_quotes (
  quote_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  service_request_id UUID NOT NULL REFERENCES public.service_requests(service_request_id) ON DELETE CASCADE,
  conversation_id UUID REFERENCES public.conversations(conversation_id) ON DELETE SET NULL,
  proposed_by_user_id TEXT NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
  proposer_role VARCHAR(16) NOT NULL CHECK (proposer_role IN ('worker', 'customer')),
  parent_quote_id UUID REFERENCES public.booking_quotes(quote_id) ON DELETE SET NULL,
  amount_bdt NUMERIC(10, 2) NOT NULL CHECK (amount_bdt > 0),
  breakdown TEXT,
  terms TEXT,
  status VARCHAR(24) NOT NULL DEFAULT 'Pending'
    CHECK (status IN ('Pending', 'Accepted', 'Rejected', 'Countered', 'Expired')),
  responded_by_user_id TEXT,
  responded_at TIMESTAMPTZ,
  rejection_reason TEXT,
  expires_at TIMESTAMPTZ,
  idempotency_key VARCHAR(128),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_booking_quotes_sr_created
  ON public.booking_quotes (service_request_id, created_at DESC);

CREATE UNIQUE INDEX IF NOT EXISTS uq_booking_quotes_one_pending
  ON public.booking_quotes (service_request_id)
  WHERE status = 'Pending';

CREATE UNIQUE INDEX IF NOT EXISTS uq_booking_quotes_idempotency
  ON public.booking_quotes (service_request_id, proposed_by_user_id, idempotency_key)
  WHERE idempotency_key IS NOT NULL;

ALTER TABLE public.booking_quotes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Booking Quotes Participant Read" ON public.booking_quotes;
CREATE POLICY "Booking Quotes Participant Read"
  ON public.booking_quotes
  FOR SELECT
  USING (
    public.is_skavia_admin()
    OR EXISTS (
      SELECT 1
      FROM public.service_requests sr
      LEFT JOIN public.worker_profiles wp ON wp.worker_profile_id = sr.worker_profile_id
      WHERE sr.service_request_id = booking_quotes.service_request_id
        AND (sr.client_id = public.skavia_uid() OR wp.user_id = public.skavia_uid())
    )
  );

DROP POLICY IF EXISTS "Booking Quotes No Direct Write" ON public.booking_quotes;
CREATE POLICY "Booking Quotes No Direct Write"
  ON public.booking_quotes
  FOR ALL
  USING (false)
  WITH CHECK (false);

-- 3. Link structured quote events into chat messages
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS quote_id UUID REFERENCES public.booking_quotes(quote_id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS message_type VARCHAR(32) NOT NULL DEFAULT 'text'
    CHECK (message_type IN ('text', 'quote_proposal', 'quote_counter', 'quote_accepted', 'quote_rejected', 'system'));

-- 4. Server-side branch resolution & validation on service_requests
CREATE OR REPLACE FUNCTION public.fn_resolve_service_request_branch()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_worker_branch UUID;
  v_branch_exists BOOLEAN := FALSE;
BEGIN
  IF NEW.worker_profile_id IS NOT NULL THEN
    SELECT wp.branch_id INTO v_worker_branch
    FROM public.worker_profiles wp
    WHERE wp.worker_profile_id = NEW.worker_profile_id;
  END IF;

  IF NEW.branch_id IS NOT NULL THEN
    SELECT EXISTS (
      SELECT 1 FROM public.branches b WHERE b.branch_id = NEW.branch_id
    ) INTO v_branch_exists;
    IF NOT v_branch_exists THEN
      RAISE EXCEPTION 'Invalid branch_id on service_request.' USING ERRCODE = '23503';
    END IF;
    IF v_worker_branch IS NOT NULL AND NEW.branch_id <> v_worker_branch THEN
      RAISE EXCEPTION 'Selected branch does not match assigned specialist branch.' USING ERRCODE = '42501';
    END IF;
  ELSE
    NEW.branch_id := v_worker_branch;
  END IF;

  IF NEW.branch_id IS NULL THEN
    SELECT b.branch_id INTO NEW.branch_id
    FROM public.branches b
    ORDER BY b.created_at ASC
    LIMIT 1;
  END IF;

  RETURN NEW;
END;
$function$;

DROP TRIGGER IF EXISTS trg_resolve_service_request_branch ON public.service_requests;
CREATE TRIGGER trg_resolve_service_request_branch
  BEFORE INSERT ON public.service_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.fn_resolve_service_request_branch();

-- 5. Keep privileged-field protection intact + protect new agreement snapshot fields
CREATE OR REPLACE FUNCTION public.fn_protect_service_request_privileged_fields()
RETURNS trigger
LANGUAGE plpgsql
SET search_path TO 'pg_catalog', 'public'
AS $function$
BEGIN
  IF current_user IN ('anon', 'authenticated') THEN
    IF TG_OP = 'INSERT' THEN
      IF COALESCE(NEW.status, 'Requested') NOT IN ('Requested', 'AwaitingPayment')
         OR COALESCE(NEW.payment_status, 'Unpaid') NOT IN ('Unpaid', 'Pending')
         OR COALESCE(NEW.escrow_status, 'None') <> 'None'
         OR COALESCE(NEW.negotiation_status, 'None') NOT IN ('None', 'PendingWorkerQuote')
         OR NEW.agreed_price_accepted_at IS NOT NULL
         OR NEW.agreed_price_accepted_by IS NOT NULL
         OR NEW.accepted_quote_id IS NOT NULL
         OR NEW.otp_hash IS NOT NULL
         OR NEW.otp_verified_at IS NOT NULL
         OR NEW.completed_at IS NOT NULL THEN
        RAISE EXCEPTION 'Direct client insertion of privileged service_request state is prohibited.' USING ERRCODE = '42501';
      END IF;
    ELSE
      IF (
        OLD.client_id IS DISTINCT FROM NEW.client_id
        OR OLD.worker_profile_id IS DISTINCT FROM NEW.worker_profile_id
        OR OLD.branch_id IS DISTINCT FROM NEW.branch_id
        OR OLD.status IS DISTINCT FROM NEW.status
        OR OLD.payment_status IS DISTINCT FROM NEW.payment_status
        OR OLD.escrow_status IS DISTINCT FROM NEW.escrow_status
        OR OLD.agreed_price IS DISTINCT FROM NEW.agreed_price
        OR OLD.agreed_price_accepted_at IS DISTINCT FROM NEW.agreed_price_accepted_at
        OR OLD.agreed_price_accepted_by IS DISTINCT FROM NEW.agreed_price_accepted_by
        OR OLD.accepted_quote_id IS DISTINCT FROM NEW.accepted_quote_id
        OR OLD.negotiation_status IS DISTINCT FROM NEW.negotiation_status
        OR OLD.otp_hash IS DISTINCT FROM NEW.otp_hash
        OR OLD.otp_verified_at IS DISTINCT FROM NEW.otp_verified_at
        OR OLD.completed_at IS DISTINCT FROM NEW.completed_at
      ) THEN
        RAISE EXCEPTION 'Privileged service_request lifecycle or financial fields cannot be modified directly by client.'
          USING ERRCODE = '42501';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$function$;

-- 6. Authoritative Booking Request Creation + Linked Conversation RPC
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
      WHERE c.service_request_id = v_existing.service_request_id
      ORDER BY c.created_at DESC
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

  -- Create or link the booking conversation immediately for pre-payment negotiation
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

-- 7. Submit Quote / Counter-Offer RPC
CREATE OR REPLACE FUNCTION public.submit_booking_quote(
  p_service_request_id UUID,
  p_amount_bdt NUMERIC,
  p_breakdown TEXT DEFAULT NULL,
  p_terms TEXT DEFAULT NULL,
  p_conversation_id UUID DEFAULT NULL,
  p_idempotency_key TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_sr public.service_requests%ROWTYPE;
  v_worker_uid TEXT;
  v_role VARCHAR(16);
  v_other_uid TEXT;
  v_conv_id UUID := p_conversation_id;
  v_pending_quote public.booking_quotes%ROWTYPE;
  v_existing_idem public.booking_quotes%ROWTYPE;
  v_quote_id UUID;
  v_msg_type VARCHAR(32);
  v_amount NUMERIC(10, 2) := ROUND(COALESCE(p_amount_bdt, 0), 2);
  v_idem TEXT := NULLIF(trim(COALESCE(p_idempotency_key, '')), '');
  v_clean_breakdown TEXT := NULLIF(trim(COALESCE(p_breakdown, '')), '');
  v_clean_terms TEXT := NULLIF(trim(COALESCE(p_terms, '')), '');
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

  IF v_amount <= 0 THEN
    RETURN jsonb_build_object('success', false, 'error', 'Quote amount must be greater than zero.');
  END IF;

  SELECT * INTO v_sr
  FROM public.service_requests
  WHERE service_request_id = p_service_request_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Booking not found.');
  END IF;

  IF v_sr.status IN ('Completed', 'Cancelled', 'Rejected') THEN
    RETURN jsonb_build_object('success', false, 'error', 'Price negotiation is closed for this booking.');
  END IF;

  IF v_sr.payment_status IN ('EscrowHeld', 'Released', 'Paid') OR v_sr.agreed_price_accepted_at IS NOT NULL OR v_sr.negotiation_status = 'Agreed' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Price is already finalized and locked for this booking.');
  END IF;

  SELECT wp.user_id INTO v_worker_uid
  FROM public.worker_profiles wp
  WHERE wp.worker_profile_id = v_sr.worker_profile_id;

  IF v_sr.client_id = v_uid THEN
    v_role := 'customer';
    v_other_uid := v_worker_uid;
  ELSIF v_worker_uid = v_uid THEN
    v_role := 'worker';
    v_other_uid := v_sr.client_id;
  ELSE
    RETURN jsonb_build_object('success', false, 'error', 'Forbidden: you are not a participant of this booking.');
  END IF;

  IF v_idem IS NOT NULL THEN
    SELECT * INTO v_existing_idem
    FROM public.booking_quotes
    WHERE service_request_id = p_service_request_id
      AND proposed_by_user_id = v_uid
      AND idempotency_key = v_idem;
    IF FOUND THEN
      RETURN jsonb_build_object('success', true, 'idempotent', true, 'quote_id', v_existing_idem.quote_id, 'status', v_existing_idem.status);
    END IF;
  END IF;

  IF v_conv_id IS NULL THEN
    SELECT c.conversation_id INTO v_conv_id
    FROM public.conversations c
    WHERE c.service_request_id = p_service_request_id
    ORDER BY c.created_at DESC
    LIMIT 1;
  END IF;

  IF v_conv_id IS NULL AND v_other_uid IS NOT NULL THEN
    INSERT INTO public.conversations (service_request_id, participant_one, participant_two, last_message_at, created_at)
    VALUES (p_service_request_id, v_sr.client_id, v_worker_uid, NOW(), NOW())
    RETURNING conversation_id INTO v_conv_id;
  END IF;

  SELECT * INTO v_pending_quote
  FROM public.booking_quotes
  WHERE service_request_id = p_service_request_id AND status = 'Pending'
  FOR UPDATE;

  IF FOUND THEN
    UPDATE public.booking_quotes
    SET status = CASE WHEN proposed_by_user_id = v_uid THEN 'Expired' ELSE 'Countered' END,
        responded_by_user_id = CASE WHEN proposed_by_user_id = v_uid THEN NULL ELSE v_uid END,
        responded_at = NOW()
    WHERE quote_id = v_pending_quote.quote_id;
  END IF;

  INSERT INTO public.booking_quotes (
    service_request_id,
    conversation_id,
    proposed_by_user_id,
    proposer_role,
    parent_quote_id,
    amount_bdt,
    breakdown,
    terms,
    status,
    expires_at,
    idempotency_key
  ) VALUES (
    p_service_request_id,
    v_conv_id,
    v_uid,
    v_role,
    v_pending_quote.quote_id,
    v_amount,
    v_clean_breakdown,
    v_clean_terms,
    'Pending',
    NOW() + INTERVAL '48 hours',
    v_idem
  )
  RETURNING quote_id INTO v_quote_id;

  UPDATE public.service_requests
  SET negotiation_status = CASE WHEN v_role = 'worker' THEN 'AwaitingCustomerAcceptance' ELSE 'CounteredByCustomer' END,
      updated_at = NOW()
  WHERE service_request_id = p_service_request_id;

  v_msg_type := CASE WHEN v_role = 'worker' THEN 'quote_proposal' ELSE 'quote_counter' END;

  IF v_conv_id IS NOT NULL THEN
    INSERT INTO public.messages (conversation_id, sender_id, message_text, quote_id, message_type, is_read, created_at)
    VALUES (
      v_conv_id,
      v_uid,
      CASE
        WHEN v_role = 'worker' THEN format('Proposed quote: ৳%s%s', ROUND(v_amount, 0), COALESCE(' — ' || v_clean_breakdown, ''))
        ELSE format('Counter-offer: ৳%s%s', ROUND(v_amount, 0), COALESCE(' — ' || v_clean_breakdown, ''))
      END,
      v_quote_id,
      v_msg_type,
      false,
      NOW()
    );

    UPDATE public.conversations
    SET last_message_at = NOW()
    WHERE conversation_id = v_conv_id;
  END IF;

  IF v_other_uid IS NOT NULL AND v_other_uid <> '' THEN
    INSERT INTO public.notifications (user_id, title, body, type, reference_id)
    VALUES (
      v_other_uid,
      CASE WHEN v_role = 'worker' THEN 'New Price Proposal Received' ELSE 'Customer Sent a Counter-Offer' END,
      format('Quote amount: ৳%s. Open booking chat to review and respond.', ROUND(v_amount, 0)),
      v_msg_type,
      p_service_request_id
    );
  END IF;

  INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
  VALUES (
    v_uid,
    CASE WHEN v_role = 'worker' THEN 'booking_quote.proposed' ELSE 'booking_quote.countered' END,
    'booking_quote',
    v_quote_id,
    jsonb_build_object('service_request_id', p_service_request_id, 'amount_bdt', v_amount, 'proposer_role', v_role)
  );

  RETURN jsonb_build_object(
    'success', true,
    'idempotent', false,
    'quote_id', v_quote_id,
    'service_request_id', p_service_request_id,
    'conversation_id', v_conv_id,
    'amount_bdt', v_amount,
    'status', 'Pending',
    'negotiation_status', CASE WHEN v_role = 'worker' THEN 'AwaitingCustomerAcceptance' ELSE 'CounteredByCustomer' END
  );
END;
$function$;

-- 8. Accept / Reject Quote RPC (Strictly enforces: only Customer may accept Worker's final Pending quote)
CREATE OR REPLACE FUNCTION public.respond_to_booking_quote(
  p_quote_id UUID,
  p_decision TEXT,
  p_reason TEXT DEFAULT NULL
)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'pg_catalog', 'public'
AS $function$
DECLARE
  v_uid TEXT := public.skavia_uid();
  v_quote public.booking_quotes%ROWTYPE;
  v_sr public.service_requests%ROWTYPE;
  v_worker_uid TEXT;
  v_other_uid TEXT;
  v_decision TEXT := lower(trim(COALESCE(p_decision, '')));
  v_reason TEXT := NULLIF(trim(COALESCE(p_reason, '')), '');
  v_now TIMESTAMPTZ := NOW();
BEGIN
  IF v_uid IS NULL OR v_uid = '' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Authentication required.');
  END IF;

  IF v_decision NOT IN ('accept', 'reject') THEN
    RETURN jsonb_build_object('success', false, 'error', 'Decision must be accept or reject.');
  END IF;

  SELECT * INTO v_quote
  FROM public.booking_quotes
  WHERE quote_id = p_quote_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Quote proposal not found.');
  END IF;

  SELECT * INTO v_sr
  FROM public.service_requests
  WHERE service_request_id = v_quote.service_request_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('success', false, 'error', 'Associated booking not found.');
  END IF;

  SELECT wp.user_id INTO v_worker_uid
  FROM public.worker_profiles wp
  WHERE wp.worker_profile_id = v_sr.worker_profile_id;

  IF v_uid <> v_sr.client_id AND v_uid <> v_worker_uid THEN
    RETURN jsonb_build_object('success', false, 'error', 'Forbidden: you are not a booking participant.');
  END IF;

  IF v_quote.status = 'Accepted' AND v_decision = 'accept' THEN
    RETURN jsonb_build_object(
      'success', true,
      'idempotent', true,
      'quote_id', v_quote.quote_id,
      'service_request_id', v_sr.service_request_id,
      'agreed_price', v_sr.agreed_price,
      'negotiation_status', v_sr.negotiation_status
    );
  END IF;

  IF v_quote.status <> 'Pending' THEN
    RETURN jsonb_build_object('success', false, 'error', format('Quote is no longer pending (current status: %s).', v_quote.status));
  END IF;

  IF v_quote.expires_at IS NOT NULL AND v_quote.expires_at < v_now THEN
    UPDATE public.booking_quotes SET status = 'Expired' WHERE quote_id = v_quote.quote_id;
    RETURN jsonb_build_object('success', false, 'error', 'This quote proposal has expired.');
  END IF;

  IF v_sr.payment_status IN ('EscrowHeld', 'Released', 'Paid') OR v_sr.agreed_price_accepted_at IS NOT NULL OR v_sr.negotiation_status = 'Agreed' THEN
    RETURN jsonb_build_object('success', false, 'error', 'Price agreement is already locked for this booking.');
  END IF;

  v_other_uid := CASE WHEN v_uid = v_sr.client_id THEN v_worker_uid ELSE v_sr.client_id END;

  IF v_decision = 'accept' THEN
    -- Strict rule: Only the customer may accept the worker's final proposal
    IF v_uid <> v_sr.client_id OR v_quote.proposer_role <> 'worker' THEN
      RETURN jsonb_build_object('success', false, 'error', 'Only the booking customer can accept a specialist quote proposal.');
    END IF;

    UPDATE public.booking_quotes
    SET status = 'Accepted',
        responded_by_user_id = v_uid,
        responded_at = v_now
    WHERE quote_id = v_quote.quote_id;

    UPDATE public.booking_quotes
    SET status = 'Expired'
    WHERE service_request_id = v_sr.service_request_id
      AND quote_id <> v_quote.quote_id
      AND status = 'Pending';

    UPDATE public.service_requests
    SET agreed_price = v_quote.amount_bdt,
        agreed_price_accepted_at = v_now,
        agreed_price_accepted_by = v_uid,
        accepted_quote_id = v_quote.quote_id,
        negotiation_status = 'Agreed',
        status = CASE WHEN status = 'Requested' THEN 'AwaitingPayment' ELSE status END,
        updated_at = v_now
    WHERE service_request_id = v_sr.service_request_id;

    IF v_quote.conversation_id IS NOT NULL THEN
      INSERT INTO public.messages (conversation_id, sender_id, message_text, quote_id, message_type, is_read, created_at)
      VALUES (
        v_quote.conversation_id,
        v_uid,
        format('Accepted final price agreement: ৳%s. Ready for payment.', ROUND(v_quote.amount_bdt, 0)),
        v_quote.quote_id,
        'quote_accepted',
        false,
        v_now
      );
      UPDATE public.conversations SET last_message_at = v_now WHERE conversation_id = v_quote.conversation_id;
    END IF;

    IF v_other_uid IS NOT NULL THEN
      INSERT INTO public.notifications (user_id, title, body, type, reference_id)
      VALUES (
        v_other_uid,
        'Price Agreement Confirmed',
        format('Customer accepted your quote of ৳%s and is proceeding to payment.', ROUND(v_quote.amount_bdt, 0)),
        'quote_accepted',
        v_sr.service_request_id
      );
    END IF;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
      v_uid,
      'booking_quote.accepted',
      'booking_quote',
      v_quote.quote_id,
      jsonb_build_object('service_request_id', v_sr.service_request_id, 'agreed_price', v_quote.amount_bdt)
    );

    RETURN jsonb_build_object(
      'success', true,
      'idempotent', false,
      'quote_id', v_quote.quote_id,
      'service_request_id', v_sr.service_request_id,
      'agreed_price', v_quote.amount_bdt,
      'negotiation_status', 'Agreed',
      'accepted_at', v_now
    );
  ELSE
    IF v_quote.proposed_by_user_id = v_uid THEN
      RETURN jsonb_build_object('success', false, 'error', 'You cannot reject your own quote; submit a revised quote instead.');
    END IF;

    UPDATE public.booking_quotes
    SET status = 'Rejected',
        responded_by_user_id = v_uid,
        responded_at = v_now,
        rejection_reason = v_reason
    WHERE quote_id = v_quote.quote_id;

    UPDATE public.service_requests
    SET negotiation_status = 'Rejected',
        updated_at = v_now
    WHERE service_request_id = v_sr.service_request_id;

    IF v_quote.conversation_id IS NOT NULL THEN
      INSERT INTO public.messages (conversation_id, sender_id, message_text, quote_id, message_type, is_read, created_at)
      VALUES (
        v_quote.conversation_id,
        v_uid,
        format('Declined quote of ৳%s%s', ROUND(v_quote.amount_bdt, 0), COALESCE(' — ' || v_reason, '')),
        v_quote.quote_id,
        'quote_rejected',
        false,
        v_now
      );
      UPDATE public.conversations SET last_message_at = v_now WHERE conversation_id = v_quote.conversation_id;
    END IF;

    IF v_other_uid IS NOT NULL THEN
      INSERT INTO public.notifications (user_id, title, body, type, reference_id)
      VALUES (
        v_other_uid,
        'Quote Proposal Declined',
        format('The quote of ৳%s was declined. Open booking chat to send a revised offer.', ROUND(v_quote.amount_bdt, 0)),
        'quote_rejected',
        v_sr.service_request_id
      );
    END IF;

    INSERT INTO public.audit_logs (user_id, action, entity_type, entity_id, details)
    VALUES (
      v_uid,
      'booking_quote.rejected',
      'booking_quote',
      v_quote.quote_id,
      jsonb_build_object('service_request_id', v_sr.service_request_id, 'reason', v_reason)
    );

    RETURN jsonb_build_object(
      'success', true,
      'quote_id', v_quote.quote_id,
      'service_request_id', v_sr.service_request_id,
      'negotiation_status', 'Rejected'
    );
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_booking_request(UUID, TIMESTAMPTZ, TEXT, TEXT, UUID, UUID, NUMERIC, TEXT) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.submit_booking_quote(UUID, NUMERIC, TEXT, TEXT, UUID, TEXT) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.respond_to_booking_quote(UUID, TEXT, TEXT) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.create_booking_request(UUID, TIMESTAMPTZ, TEXT, TEXT, UUID, UUID, NUMERIC, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.submit_booking_quote(UUID, NUMERIC, TEXT, TEXT, UUID, TEXT) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_to_booking_quote(UUID, TEXT, TEXT) TO authenticated;

COMMIT;
