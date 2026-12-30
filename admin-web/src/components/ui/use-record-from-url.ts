'use client';

import { useEffect, useRef } from 'react';
import { useSearchParams } from 'next/navigation';

/** Global search links to `?id=` or `?q=<record id>`; this opens that record. */
export function useRecordFromUrl(open: (id: string) => void | Promise<void>) {
  const params = useSearchParams();
  const id = params?.get('id') ?? params?.get('q') ?? null;
  const openRef = useRef(open);
  useEffect(() => {
    openRef.current = open;
  });
  useEffect(() => {
    if (id) void openRef.current(id);
  }, [id]);
}
