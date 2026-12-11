-- Keep the canonical seed offerings as private reference drafts until an
-- operator has reviewed their scope and any public price.
ALTER TABLE public.services
  ADD COLUMN IF NOT EXISTS is_published BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS is_price_public BOOLEAN NOT NULL DEFAULT FALSE;

CREATE INDEX IF NOT EXISTS idx_services_published_category
  ON public.services (category_id, name)
  WHERE is_published = TRUE;

-- Older APKs read public.services directly. Restrict those reads to published
-- listings with an explicitly public, non-zero price so legacy clients cannot
-- expose an unverified stored seed amount.
DROP POLICY IF EXISTS "Public Read Services" ON public.services;
DROP POLICY IF EXISTS "Public Read Published Services" ON public.services;
CREATE POLICY "Public Read Published Services"
  ON public.services
  FOR SELECT
  TO anon, authenticated
  USING (
    is_published = TRUE
    AND is_price_public = TRUE
    AND base_price > 0
    AND length(trim(coalesce(description, ''))) >= 20
    AND EXISTS (
      SELECT 1
      FROM public.categories c
      LEFT JOIN public.branches b ON b.branch_id = c.branch_id
      WHERE c.category_id = services.category_id
        AND c.is_active = TRUE
        AND (c.branch_id IS NULL OR b.is_active = TRUE)
    )
  );

-- The current app uses this view so a published service can be shown with
-- "quote required" without revealing an unapproved value kept in base_price.
CREATE OR REPLACE VIEW public.published_services AS
SELECT
  s.service_id,
  s.category_id,
  s.name,
  s.description,
  CASE WHEN s.is_price_public THEN s.base_price ELSE NULL::numeric END AS base_price,
  s.is_price_public
FROM public.services s
WHERE s.is_published = TRUE
  AND length(trim(coalesce(s.description, ''))) >= 20
  AND EXISTS (
    SELECT 1
    FROM public.categories c
    LEFT JOIN public.branches b ON b.branch_id = c.branch_id
    WHERE c.category_id = s.category_id
      AND c.is_active = TRUE
      AND (c.branch_id IS NULL OR b.is_active = TRUE)
  );

GRANT SELECT ON public.published_services TO anon, authenticated;

COMMENT ON COLUMN public.services.is_published IS
  'Explicitly reviewed and approved for public catalog visibility.';
COMMENT ON COLUMN public.services.is_price_public IS
  'Explicit approval to expose base_price; false means show quote required.';
COMMENT ON VIEW public.published_services IS
  'Customer/mobile catalog view. Hides unpublished services and masks unapproved prices.';
