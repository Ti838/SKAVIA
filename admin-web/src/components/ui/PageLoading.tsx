/** Shown the moment a menu item is clicked, until the page is ready. */
export function PageLoading() {
  const block = 'rounded-2xl bg-[var(--bg-surface-subtle)]';
  return (
    <div role="status" aria-label="Loading" className="animate-pulse space-y-6 motion-reduce:animate-none">
      <div className="space-y-3">
        <div className={`h-9 w-56 max-w-full ${block}`} />
        <div className={`h-4 w-80 max-w-full ${block}`} />
      </div>
      <div className={`h-11 w-full ${block}`} />
      <div className={`h-72 w-full ${block}`} />
    </div>
  );
}
