-- The API joins two tables by their foreign keys and refuses when it finds two ways.
-- 1. saved_workers had both of its foreign keys as its primary key, so the API read it as a second link
--    between workers and users. Every list that shows a worker's name failed. A key of its own ends that.
-- 2. service_requests pointed to users twice (client and canceller), so a worker's list of new requests failed.
--    The canceller stays as a plain value written by the server.
-- Safe to run twice. Deletes nothing.

ALTER TABLE public.saved_workers ADD COLUMN IF NOT EXISTS saved_worker_id UUID NOT NULL DEFAULT gen_random_uuid();

DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM pg_constraint c
    WHERE c.conrelid = 'public.saved_workers'::regclass AND c.contype = 'p' AND array_length(c.conkey, 1) = 2
  ) THEN
    ALTER TABLE public.saved_workers DROP CONSTRAINT saved_workers_pkey;
    ALTER TABLE public.saved_workers ADD CONSTRAINT saved_workers_pkey PRIMARY KEY (saved_worker_id);
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conrelid = 'public.saved_workers'::regclass AND conname = 'saved_workers_user_worker_key'
  ) THEN
    ALTER TABLE public.saved_workers ADD CONSTRAINT saved_workers_user_worker_key UNIQUE (user_id, worker_profile_id);
  END IF;
END $$;

ALTER TABLE public.service_requests DROP CONSTRAINT IF EXISTS service_requests_cancelled_by_fkey;
COMMENT ON COLUMN public.service_requests.cancelled_by IS
  'User ID of the person who cancelled. No foreign key: a second link to users makes the API refuse the join to the client.';

NOTIFY pgrst, 'reload schema';
