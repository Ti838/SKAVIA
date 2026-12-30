/**
 * A small stand-in for the Supabase client, enough for CompanyDeskStore, so the
 * tests run its real filtering. Filters are applied as PostgREST would.
 */
type Row = Record<string, unknown>;

export class FakeDeskDb {
  tables: Record<string, Row[]> = {};
  pushed: Row[] = [];
  pushFails = false;

  functions = {
    invoke: async (_name: string, options: { body: Row }) => {
      if (this.pushFails) return { data: null, error: { message: 'unauthorized' } };
      this.pushed.push(options.body);
      return { data: {}, error: null };
    },
  };

  table(name: string): Row[] {
    return (this.tables[name] ??= []);
  }

  from(name: string) {
    const table = (tableName: string) => this.table(tableName);
    const filters: Array<(row: Row) => boolean> = [];
    let columns = '';
    let update: Row | null = null;
    let order: { column: string; ascending: boolean } | null = null;
    let limit = Infinity;

    const query = {
      select(value: string) {
        columns = value;
        return query;
      },
      eq(column: string, value: unknown) {
        filters.push((r) => r[column] === value);
        return query;
      },
      is(column: string, value: null) {
        filters.push((r) => (r[column] ?? null) === value);
        return query;
      },
      in(column: string, values: unknown[]) {
        filters.push((r) => values.includes(r[column]));
        return query;
      },
      gte(column: string, value: string) {
        filters.push((r) => Date.parse(String(r[column])) >= Date.parse(value));
        return query;
      },
      order(column: string, options: { ascending: boolean; referencedTable?: string }) {
        if (!options.referencedTable) order = { column, ascending: options.ascending };
        return query;
      },
      limit(count: number, options?: { referencedTable?: string }) {
        if (!options) limit = count;
        return query;
      },
      insert(row: Row) {
        table(name).push({ ...row });
        return Promise.resolve({ error: null });
      },
      update(values: Row) {
        update = values;
        return query;
      },
      then(resolve: (result: { data: Row[]; error: null }) => unknown) {
        let found = table(name).filter((r) => filters.every((f) => f(r)));
        if (update) {
          for (const r of found) Object.assign(r, update);
          return Promise.resolve(resolve({ data: [], error: null }));
        }
        if (order) {
          const { column, ascending } = order;
          found = [...found].sort(
            (a, b) => String(a[column]).localeCompare(String(b[column])) * (ascending ? 1 : -1)
          );
        }
        found = found.slice(0, limit).map((r) => ({ ...r }));
        if (columns.includes('messages!')) {
          for (const r of found) {
            r.messages = table('messages')
              .filter((m) => m.conversation_id === r.conversation_id)
              .sort((a, b) => String(b.created_at).localeCompare(String(a.created_at)))
              .slice(0, 1);
          }
        }
        return Promise.resolve(resolve({ data: found, error: null }));
      },
    };
    return query;
  }
}
