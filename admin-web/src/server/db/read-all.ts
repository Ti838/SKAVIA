/** The database returns a limited number of rows per request, so read page by page. */
export async function readAllUserIds(
  page: (from: number, to: number) => PromiseLike<{
    data: Array<{ user_id: unknown }> | null;
    error: { message: string } | null;
  }>
): Promise<string[]> {
  const ids: string[] = [];
  let from = 0;
  for (;;) {
    const { data, error } = await page(from, from + 499);
    if (error) throw new Error(`Failed reading recipients: ${error.message}`);
    if (!data?.length) return ids;
    ids.push(...data.map((row) => String(row.user_id)));
    from += data.length;
  }
}
