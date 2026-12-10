'use client';

import { useEffect } from 'react';

/** Refreshes from the authenticated server API while visible; the API remains authoritative. */
export function useActivePortalRefresh(refresh: (silent?: boolean) => Promise<void>) {
  useEffect(() => {
    const run = () => {
      if (document.visibilityState === 'visible') void refresh(true);
    };
    const timer = window.setInterval(run, 15_000);
    window.addEventListener('focus', run);
    document.addEventListener('visibilitychange', run);
    return () => {
      window.clearInterval(timer);
      window.removeEventListener('focus', run);
      document.removeEventListener('visibilitychange', run);
    };
  }, [refresh]);
}
