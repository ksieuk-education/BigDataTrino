CREATE SCHEMA IF NOT EXISTS clickhouse.dwh;

CREATE SCHEMA IF NOT EXISTS clickhouse.analytics;

DROP TABLE IF EXISTS clickhouse.dwh.source_sales;

CREATE TABLE clickhouse.dwh.source_sales WITH (engine='MergeTree') AS
SELECT id,
trim(customer_first_name) AS customer_first_name,
trim(customer_last_name) AS customer_last_name,
customer_age,
trim(customer_email) AS customer_email,
trim(customer_country) AS customer_country,
trim(customer_postal_code) AS customer_postal_code,
trim(customer_pet_type) AS customer_pet_type,
trim(customer_pet_name) AS customer_pet_name,
trim(customer_pet_breed) AS customer_pet_breed,
trim(seller_first_name) AS seller_first_name,
trim(seller_last_name) AS seller_last_name,
trim(seller_email) AS seller_email,
trim(seller_country) AS seller_country,
trim(seller_postal_code) AS seller_postal_code,
trim(product_name) AS product_name,
trim(product_category) AS product_category,
product_price,
product_quantity,
sale_date,
sale_customer_id,
sale_seller_id,
sale_product_id,
sale_quantity,
sale_total_price,
trim(store_name) AS store_name,
trim(store_location) AS store_location,
trim(store_city) AS store_city,
trim(store_state) AS store_state,
trim(store_country) AS store_country,
trim(store_phone) AS store_phone,
trim(store_email) AS store_email,
trim(pet_category) AS pet_category,
product_weight,
trim(product_color) AS product_color,
trim(product_size) AS product_size,
trim(product_brand) AS product_brand,
trim(product_material) AS product_material,
trim(product_description) AS product_description,
product_rating,
product_reviews,
product_release_date,
product_expiry_date,
trim(supplier_name) AS supplier_name,
trim(supplier_contact) AS supplier_contact,
trim(supplier_email) AS supplier_email,
trim(supplier_phone) AS supplier_phone,
trim(supplier_address) AS supplier_address,
trim(supplier_city) AS supplier_city,
trim(supplier_country) AS supplier_country,
source_id,
trim(source_file) AS source_file
FROM (SELECT * FROM clickhouse.raw.mock_data UNION ALL SELECT * FROM postgresql.public.mock_data) sources;

DROP TABLE IF EXISTS clickhouse.dwh.dim_customer;

CREATE TABLE clickhouse.dwh.dim_customer WITH (engine='MergeTree') AS
SELECT source_id AS customer_id, customer_first_name,customer_last_name,customer_age,customer_email,customer_country,customer_postal_code,customer_pet_type,customer_pet_name,customer_pet_breed FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.dim_seller;

CREATE TABLE clickhouse.dwh.dim_seller WITH (engine='MergeTree') AS
SELECT source_id AS seller_id, seller_first_name,seller_last_name,seller_email,seller_country,seller_postal_code FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.dim_product;

CREATE TABLE clickhouse.dwh.dim_product WITH (engine='MergeTree') AS
SELECT source_id AS product_id, product_name,product_category,product_price,product_quantity,product_weight,product_color,product_size,product_brand,product_material,product_description,product_rating,product_reviews,product_release_date,product_expiry_date,pet_category FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.dim_store;

CREATE TABLE clickhouse.dwh.dim_store WITH (engine='MergeTree') AS
SELECT source_id AS store_id, store_name,store_location,store_city,store_state,store_country,store_phone,store_email FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.dim_supplier;

CREATE TABLE clickhouse.dwh.dim_supplier WITH (engine='MergeTree') AS
SELECT source_id AS supplier_id, supplier_name,supplier_contact,supplier_email,supplier_phone,supplier_address,supplier_city,supplier_country FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.dim_date;

CREATE TABLE clickhouse.dwh.dim_date WITH (engine='MergeTree') AS
SELECT DISTINCT CAST(EXTRACT(YEAR FROM sale_date)*10000+EXTRACT(MONTH FROM sale_date)*100+EXTRACT(DAY FROM sale_date) AS INTEGER) AS date_key,
 sale_date, CAST(EXTRACT(YEAR FROM sale_date) AS INTEGER) AS year,
 CAST(EXTRACT(MONTH FROM sale_date) AS INTEGER) AS month,
 CAST(EXTRACT(QUARTER FROM sale_date) AS INTEGER) AS quarter
 FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.fact_sales;

CREATE TABLE clickhouse.dwh.fact_sales WITH (engine='MergeTree') AS
SELECT source_id AS sale_id, source_id AS customer_id, source_id AS seller_id,
 source_id AS product_id, source_id AS store_id, source_id AS supplier_id,
 CAST(EXTRACT(YEAR FROM sale_date)*10000+EXTRACT(MONTH FROM sale_date)*100+EXTRACT(DAY FROM sale_date) AS INTEGER) AS date_key,
 sale_quantity, sale_total_price FROM clickhouse.dwh.source_sales;

DROP TABLE IF EXISTS clickhouse.dwh.sales_enriched;

CREATE TABLE clickhouse.dwh.sales_enriched WITH (engine='MergeTree') AS
SELECT f.*, d.sale_date, c.customer_email,c.customer_country,p.product_name,p.product_category,
 p.product_price,p.product_rating,p.product_reviews,s.store_name,s.store_city,s.store_country,
 u.supplier_name,u.supplier_country
 FROM clickhouse.dwh.fact_sales f
 JOIN clickhouse.dwh.dim_date d ON f.date_key=d.date_key
 JOIN clickhouse.dwh.dim_customer c ON f.customer_id=c.customer_id
 JOIN clickhouse.dwh.dim_product p ON f.product_id=p.product_id
 JOIN clickhouse.dwh.dim_store s ON f.store_id=s.store_id
 JOIN clickhouse.dwh.dim_supplier u ON f.supplier_id=u.supplier_id;
