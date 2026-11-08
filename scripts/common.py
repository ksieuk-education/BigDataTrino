import json
import os
from datetime import date
from decimal import Decimal
from pathlib import Path

import clickhouse_connect
import psycopg
from producer.data import events, DECIMAL_FIELDS, DATE_FIELDS

SCHEMA = json.loads(Path('/app/sql/schema.json').read_text())
COLUMNS = list(SCHEMA)


def postgres():
    return psycopg.connect(os.environ['PG_DSN'])


def clickhouse():
    return clickhouse_connect.get_client(host=os.environ['CH_HOST'], username='lab', password='lab')


def source_rows():
    for event in events():
        for name in DECIMAL_FIELDS:
            if event[name] is not None:
                event[name] = Decimal(event[name])
        for name in DATE_FIELDS:
            if event[name] is not None:
                event[name] = date.fromisoformat(event[name])
        yield event
