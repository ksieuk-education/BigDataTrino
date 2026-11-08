"""Only loads raw sources. All analytical transformations are done by Trino."""
from scripts.common import COLUMNS, SCHEMA, postgres, clickhouse, source_rows


def ch_type(pg_type):
    if pg_type in ('integer','bigint'):
        return 'Int64'
    if pg_type == 'date':
        return 'Date'
    if pg_type.startswith('numeric'):
        return pg_type.replace('numeric','Decimal')
    return 'String'


def main():
    rows = list(source_rows())
    pg_rows = [[r[c] for c in COLUMNS] for r in rows if r['source_id'] > 5000]
    ch_rows = [[r[c] for c in COLUMNS] for r in rows if r['source_id'] <= 5000]
    assert len(pg_rows) == len(ch_rows) == 5000
    definitions = ','.join(f'{c} {t}' for c,t in SCHEMA.items())
    with postgres() as pg:
        pg.execute('DROP TABLE IF EXISTS public.mock_data')
        pg.execute(f'CREATE TABLE public.mock_data ({definitions},PRIMARY KEY(source_id))')
        with pg.cursor().copy(f'COPY public.mock_data ({",".join(COLUMNS)}) FROM STDIN') as copy:
            for row in pg_rows:
                copy.write_row(row)
    ch = clickhouse()
    ch.command('CREATE DATABASE IF NOT EXISTS raw')
    ch.command('DROP TABLE IF EXISTS raw.mock_data SYNC')
    definitions = ','.join(f'`{c}` ' + (ch_type(t) if c == 'source_id' else f'Nullable({ch_type(t)})')
                           for c,t in SCHEMA.items())
    ch.command(f'CREATE TABLE raw.mock_data ({definitions}) ENGINE=MergeTree ORDER BY source_id')
    ch.insert('raw.mock_data',ch_rows,column_names=COLUMNS)
    ch.close()
    print('Loaded: ClickHouse files 0..4 = 5000 rows; PostgreSQL files 5..9 = 5000 rows')


if __name__ == '__main__':
    main()
