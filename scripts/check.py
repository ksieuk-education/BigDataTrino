from decimal import Decimal
from pathlib import Path

from scripts.common import COLUMNS, SCHEMA, postgres, clickhouse, source_rows

with postgres() as pg:
    ch = clickhouse()
    assert pg.execute('SELECT count(*),min(source_id),max(source_id) FROM mock_data').fetchone() == (5000,5001,10000)
    assert tuple(ch.query('SELECT count(*),min(source_id),max(source_id) FROM raw.mock_data').first_row) == (5000,1,5000)
    expected = {r['source_id']:r for r in source_rows()}
    definitions = ','.join(f'{c} {t}' for c,t in SCHEMA.items())
    pg.execute(f'CREATE TEMP TABLE reference_raw ({definitions}) ON COMMIT DROP')
    with pg.cursor().copy(f'COPY reference_raw ({",".join(COLUMNS)}) FROM STDIN') as copy:
        for row in expected.values():
            copy.write_row([row[c] for c in COLUMNS])
    pg.execute('''CREATE TEMP VIEW sales_enriched AS SELECT r.*,
        source_id AS customer_id,source_id AS seller_id,source_id AS product_id,
        source_id AS store_id,source_id AS supplier_id FROM reference_raw r''')
    ignored = {'id','sale_customer_id','sale_seller_id','sale_product_id','source_id','source_file'}
    fields = [c for c in COLUMNS if c not in ignored]
    def prefix(name):
        if name.startswith('sale_'): return 'f'
        if name.startswith('customer_'): return 'c'
        if name.startswith('seller_'): return 'se'
        if name.startswith('store_'): return 's'
        if name.startswith('supplier_'): return 'u'
        return 'p'
    select = ','.join(('d' if c=='sale_date' else prefix(c))+'.'+c for c in fields)
    rebuilt = ch.query(f'''SELECT f.sale_id,{select} FROM dwh.fact_sales f
        JOIN dwh.dim_customer c ON f.customer_id=c.customer_id
        JOIN dwh.dim_seller se ON f.seller_id=se.seller_id
        JOIN dwh.dim_product p ON f.product_id=p.product_id
        JOIN dwh.dim_store s ON f.store_id=s.store_id
        JOIN dwh.dim_supplier u ON f.supplier_id=u.supplier_id
        JOIN dwh.dim_date d ON f.date_key=d.date_key''').result_rows
    assert len(rebuilt)==10000
    seen=set()
    for row in rebuilt:
        key=row[0]
        assert key not in seen,key
        seen.add(key)
        for name,value in zip(fields,row[1:]):
            assert value==expected[key][name],(key,name,value,expected[key][name])
    metrics=ch.query('SELECT count(*),uniqExact(sale_id),sum(sale_quantity),sum(sale_total_price) FROM dwh.fact_sales').first_row
    assert tuple(metrics)==(10000,10000,54623,Decimal('2529852.12')),metrics
    for path in sorted(Path('/app/sql/reports').glob('*.sql')):
        sql=path.read_text().replace('FROM clickhouse.dwh.sales_enriched','FROM sales_enriched').replace('AS DOUBLE)','AS DOUBLE PRECISION)')
        cursor=pg.execute(sql)
        columns=[c.name for c in cursor.description]
        keys={'report_products':['product_name','product_category'],
              'report_quality':['product_name','product_category'],
              'report_customers':['customer_id'],'report_stores':['store_id'],
              'report_suppliers':['supplier_id'],'report_time':['year','month']}[path.stem]
        indices=[columns.index(c) for c in keys]
        reference={tuple(row[i] for i in indices):row for row in cursor.fetchall()}
        rows=ch.query(f'SELECT {",".join(columns)} FROM analytics.{path.stem}').result_rows
        assert len(rows)==len(reference),(path.stem,len(rows),len(reference))
        seen=set()
        for row in rows:
            key=tuple(row[i] for i in indices)
            assert key not in seen,(path.stem,key)
            seen.add(key)
            for name,value,target in zip(columns,row,reference[key]):
                if isinstance(target,(int,float,Decimal)):
                    assert value is not None and abs(Decimal(str(value))-Decimal(str(target)))<Decimal('0.000001'),(path.stem,key,name,value,target)
                else:
                    assert value==target,(path.stem,key,name,value,target)
        print(f'{path.stem}: {len(rows)} rows; all fields match independent PostgreSQL reference')
    ch.close()
print('OK: source split 5000+5000, complete star, all attributes, all six reports')
