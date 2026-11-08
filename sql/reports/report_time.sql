WITH totals AS (
 SELECT CAST(EXTRACT(YEAR FROM sale_date) AS INTEGER) AS year,
 CAST(EXTRACT(MONTH FROM sale_date) AS INTEGER) AS month,
 count(*) AS sales, sum(sale_quantity) AS units,
 sum(sale_total_price) AS revenue, avg(CAST(sale_total_price AS DECIMAL(18,6))) AS avg_order
 FROM clickhouse.dwh.sales_enriched GROUP BY EXTRACT(YEAR FROM sale_date), EXTRACT(MONTH FROM sale_date)
), periods AS (
 SELECT *, sum(revenue) OVER (PARTITION BY year) AS year_revenue,
 lag(revenue) OVER (ORDER BY year, month) AS previous_month_revenue FROM totals
)
SELECT *, revenue - previous_month_revenue AS revenue_change,
 100.0E0 * CAST(revenue - previous_month_revenue AS DOUBLE) / NULLIF(CAST(previous_month_revenue AS DOUBLE), 0.0E0) AS revenue_change_pct
FROM periods
