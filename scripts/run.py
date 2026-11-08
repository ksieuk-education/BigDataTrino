import os
from pathlib import Path

import trino


def main():
    connection = trino.dbapi.connect(host=os.environ['TRINO_HOST'],port=8080,user='lab')
    cursor = connection.cursor()
    for sql in Path('/app/sql/01_star.sql').read_text().split(';'):
        if sql.strip():
            cursor.execute(sql).fetchall()
            print(sql.strip().splitlines()[0],flush=True)
    for path in sorted(Path('/app/sql/reports').glob('*.sql')):
        cursor.execute(f'DROP TABLE IF EXISTS clickhouse.analytics.{path.stem}').fetchall()
        cursor.execute(f'CREATE TABLE clickhouse.analytics.{path.stem} '
                       f"WITH (engine='MergeTree') AS {path.read_text()}").fetchall()
        print(f'Created {path.stem} through Trino',flush=True)
    cursor.close()
    connection.close()


if __name__ == '__main__':
    main()
