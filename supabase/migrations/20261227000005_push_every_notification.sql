-- A notification row used to be only a row: a phone with the app closed heard
-- nothing about a new booking, a price or a payment. Every new row now asks
-- the send-push-notification function to deliver it.

CREATE EXTENSION IF NOT EXISTS pg_net;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC, anon, authenticated;

-- The database proves who it is with a code only it knows, made here, so no
-- key has to be copied by hand or written in the repository.
CREATE TABLE IF NOT EXISTS private.push_hook (
    only_row BOOLEAN PRIMARY KEY DEFAULT TRUE CHECK (only_row),
    token TEXT NOT NULL DEFAULT replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
    url TEXT NOT NULL
);
REVOKE ALL ON private.push_hook FROM PUBLIC, anon, authenticated;
INSERT INTO private.push_hook (url)
VALUES ('https://mfsrvtvgjrwrwapkmlxg.supabase.co/functions/v1/send-push-notification')
ON CONFLICT (only_row) DO NOTHING;

CREATE OR REPLACE FUNCTION public.is_push_hook(p_token TEXT)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, private
AS $$
    SELECT EXISTS (SELECT 1 FROM private.push_hook WHERE token = p_token);
$$;
REVOKE ALL ON FUNCTION public.is_push_hook(TEXT) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.is_push_hook(TEXT) TO service_role;

CREATE OR REPLACE FUNCTION public.fn_push_new_notification()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public, private
AS $$
DECLARE
    v_hook private.push_hook%ROWTYPE;
BEGIN
    SELECT * INTO v_hook FROM private.push_hook LIMIT 1;
    IF FOUND THEN
        PERFORM net.http_post(
            url := v_hook.url,
            body := jsonb_build_object(
                'source', TG_TABLE_NAME,
                'notificationId', COALESCE(to_jsonb(NEW) ->> 'notification_id', to_jsonb(NEW) ->> 'id')
            ),
            headers := jsonb_build_object(
                'Content-Type', 'application/json',
                'x-skavia-hook', v_hook.token
            )
        );
    END IF;
    RETURN NEW;
EXCEPTION WHEN OTHERS THEN
    -- A booking or a payment must never fail because a push could not be sent.
    RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION public.fn_push_new_notification() FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS trg_push_new_notification ON public.notifications;
CREATE TRIGGER trg_push_new_notification
    AFTER INSERT ON public.notifications
    FOR EACH ROW EXECUTE FUNCTION public.fn_push_new_notification();

DROP TRIGGER IF EXISTS trg_push_new_notification ON public.user_notifications;
CREATE TRIGGER trg_push_new_notification
    AFTER INSERT ON public.user_notifications
    FOR EACH ROW EXECUTE FUNCTION public.fn_push_new_notification();

-- The app listens to these tables, and hears only the ones published here.
-- Row security still decides which rows each person receives.
DO $$
DECLARE
    v_table TEXT;
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
        RETURN;
    END IF;
    FOREACH v_table IN ARRAY ARRAY[
        'notifications', 'user_notifications', 'messages', 'conversations',
        'service_requests', 'payments', 'booking_quotes'
    ] LOOP
        IF to_regclass('public.' || v_table) IS NOT NULL THEN
            BEGIN
                EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', v_table);
            EXCEPTION WHEN duplicate_object THEN
                NULL;
            END;
        END IF;
    END LOOP;
END $$;
