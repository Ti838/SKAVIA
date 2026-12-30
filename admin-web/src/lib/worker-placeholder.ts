/**
 * NID submission needs a worker profile to hang the review on, so it creates an empty
 * one titled "Citizen Member". Those people are customers, not specialists.
 */
export function isPlaceholderWorker(w: {
  title?: string | null;
  expected_rate?: number | string | null;
  category_id?: string | null;
}): boolean {
  return w.title === 'Citizen Member' && !Number(w.expected_rate ?? 0) && !w.category_id;
}

/** The same rule as a PostgREST `or` filter that keeps real specialists. */
export const REAL_SPECIALIST_FILTER = 'title.neq."Citizen Member",expected_rate.gt.0,category_id.not.is.null';
