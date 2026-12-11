use project;


-- Ciclo del pedido y logística

SELECT * FROM dbo.olist_orders_dataset
SELECT * FROM dbo.olist_order_items_dataset

-- Pagos y satisfacción


SELECT * FROM dbo.olist_order_payments_dataset
SELECT * FROM dbo.olist_order_reviews_dataset

-- Actores, Catálogo y ubicación

SELECT * FROM dbo.olist_customers_dataset
SELECT * FROM dbo.olist_sellers_dataset
SELECT * FROM dbo.olist_products_dataset
SELECT * FROM dbo.product_category_name_translation
SELECT * FROM dbo.olist_geolocation_dataset


USE project;
GO


-- PROCESS phase of the project

-- 1

--  This view preserves all statuses (for funnel and operational analysis) 
-- and adds clear flags to filter realized revenue (is_realized_order) and completed deliveries (is_delivered).

CREATE OR ALTER VIEW dbo.vw_orders_clean AS
SELECT
    order_id,
    customer_id,
    order_status,
    order_purchase_timestamp,
    order_approved_at,
    order_delivered_carrier_date,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    CASE
        WHEN order_status NOT IN ('canceled', 'unavailable') THEN 1
        ELSE 0
    END AS is_realized_order,
    CASE
        WHEN order_status = 'delivered' THEN 1
        ELSE 0
    END AS is_delivered
FROM dbo.olist_orders_dataset;
GO


-- 2

-- In Olist, customer_id changes per order, so grouping by customer_id obscures almost all repeat purchases. 
-- Exposing customer_unique_id from olist_customers_dataset lets us identify repeat buyers over time.

CREATE OR ALTER VIEW dbo.vw_customers_clean AS
SELECT
    customer_id,
    customer_unique_id,
    customer_zip_code_prefix,
    LOWER(LTRIM(RTRIM(customer_city))) AS customer_city,
    UPPER(LTRIM(RTRIM(customer_state))) AS customer_state
FROM dbo.olist_customers_dataset;
GO

-- 3

-- olist_geolocation_dataset contains multiple latitude/longitude pairs per geolocation_zip_code_prefix. 
-- Joining it directly to customers or sellers causes a many-to-many fan-out that inflates counts and sums, 
-- so we average the coordinates to deduplicate down to one row per zip code prefix.

CREATE OR ALTER VIEW dbo.vw_geolocation_dedup AS
SELECT
    geolocation_zip_code_prefix AS zip_code_prefix,
    AVG(CAST(geolocation_lat AS FLOAT)) AS avg_lat,
    AVG(CAST(geolocation_lng AS FLOAT)) AS avg_lng,
    MIN(LOWER(LTRIM(RTRIM(geolocation_city)))) AS sample_city,
    MIN(UPPER(LTRIM(RTRIM(geolocation_state)))) AS sample_state
FROM dbo.olist_geolocation_dataset
GROUP BY
    geolocation_zip_code_prefix;
GO

-- 4

-- Joining olist_order_items_dataset directly to olist_order_payments_dataset duplicates item price and freight_value across multiple payment 
-- rows. Keeping them in separate views preserves each table's true grain.

CREATE OR ALTER VIEW dbo.vw_fact_order_items AS
SELECT
    order_id,
    order_item_id,
    product_id,
    seller_id,
    shipping_limit_date,
    CAST(price AS DECIMAL(12, 2)) AS price,
    CAST(freight_value AS DECIMAL(12, 2)) AS freight_value
FROM dbo.olist_order_items_dataset;
GO

CREATE OR ALTER VIEW dbo.vw_fact_order_payments AS
SELECT
    order_id,
    payment_sequential,
    payment_type,
    payment_installments,
    CAST(payment_value AS DECIMAL(12, 2)) AS payment_value
FROM dbo.olist_order_payments_dataset;
GO


-- Quick verification 

SELECT COUNT(*) AS total_prefijos_unicos
FROM dbo.vw_geolocation_dedup;

SELECT order_status, COUNT(*) AS cantidad_ordenes, SUM(is_realized_order) AS ordenes_realizadas
FROM dbo.vw_orders_clean
GROUP BY order_status
ORDER BY cantidad_ordenes DESC;


-- A 

-- First, we roll up olist_order_reviews_dataset to one row per order_id, then join with vw_orders_clean to calculate actual vs. estimated delivery 
-- days and classify delivered orders with an estimated date as On-Time or Late.

USE project;
GO

CREATE OR ALTER VIEW dbo.vw_reviews_by_order AS
SELECT
    order_id,
    AVG(CAST(review_score AS FLOAT)) AS avg_review_score,
    MAX(CAST(review_score AS INT)) AS max_review_score,
    COUNT(*) AS review_row_count
FROM dbo.olist_order_reviews_dataset
GROUP BY
    order_id;
GO

CREATE OR ALTER VIEW dbo.vw_dim_orders AS
SELECT
    o.order_id,
    o.customer_id,
    c.customer_unique_id,
    o.order_status,
    o.is_realized_order,
    o.is_delivered,
    -- Marcas de tiempo completas
    o.order_purchase_timestamp,
    o.order_approved_at,
    o.order_delivered_carrier_date,
    o.order_delivered_customer_date,
    o.order_estimated_delivery_date,
    -- Columnas de fecha (sin hora) listas para enlazar con Dim_Date en Power BI
    CAST(o.order_purchase_timestamp AS DATE) AS purchase_date,
    CAST(o.order_delivered_carrier_date AS DATE) AS carrier_delivery_date,
    CAST(o.order_delivered_customer_date AS DATE) AS customer_delivery_date,
    CAST(o.order_estimated_delivery_date AS DATE) AS estimated_delivery_date,
    -- Días reales vs. fecha estimada (negativo o 0 = llegó antes o a tiempo; positivo = tarde)
    CASE
        WHEN o.order_delivered_customer_date IS NOT NULL
         AND o.order_estimated_delivery_date IS NOT NULL
        THEN DATEDIFF(
            DAY,
            CAST(o.order_estimated_delivery_date AS DATE),
            CAST(o.order_delivered_customer_date AS DATE)
        )
    END AS actual_vs_est_days,
    -- Clasificación operativa de entrega
    CASE
        WHEN o.order_status <> 'delivered'
          OR o.order_delivered_customer_date IS NULL
          OR o.order_estimated_delivery_date IS NULL THEN 'Not Delivered / Pending'
        WHEN DATEDIFF(
            DAY,
            CAST(o.order_estimated_delivery_date AS DATE),
            CAST(o.order_delivered_customer_date AS DATE)
        ) <= 0 THEN 'On-Time'
        ELSE 'Late'
    END AS delivery_status,
    r.avg_review_score,
    r.review_row_count
FROM dbo.vw_orders_clean AS o
LEFT JOIN dbo.vw_customers_clean AS c
    ON o.customer_id = c.customer_id
LEFT JOIN dbo.vw_reviews_by_order AS r
    ON o.order_id = r.order_id;
GO


-- B

-- This resolves repeat appearances by a single buyer by keeping one row per customer_unique_id and joining the deduplicated 
-- coordinates from vw_geolocation_dedup.

CREATE OR ALTER VIEW dbo.vw_dim_customer AS
WITH ranked_customers AS (
    SELECT
        customer_unique_id,
        customer_zip_code_prefix,
        customer_city,
        customer_state,
        ROW_NUMBER() OVER (
            PARTITION BY customer_unique_id
            ORDER BY customer_id
        ) AS rn
    FROM dbo.vw_customers_clean
    WHERE customer_unique_id IS NOT NULL
)
SELECT
    rc.customer_unique_id,
    rc.customer_zip_code_prefix,
    rc.customer_city,
    rc.customer_state,
    geo.avg_lat AS customer_lat,
    geo.avg_lng AS customer_lng
FROM ranked_customers AS rc
LEFT JOIN dbo.vw_geolocation_dedup AS geo
    ON rc.customer_zip_code_prefix = geo.zip_code_prefix
WHERE rc.rn = 1;
GO

-- C

-- We standardize seller city and state and join seller_zip_code_prefix to vw_geolocation_dedup so each seller 
-- gets a single average coordinate pair without row multiplication.

CREATE OR ALTER VIEW dbo.vw_dim_seller AS
SELECT
    s.seller_id,
    s.seller_zip_code_prefix,
    LOWER(LTRIM(RTRIM(s.seller_city))) AS seller_city,
    UPPER(LTRIM(RTRIM(s.seller_state))) AS seller_state,
    geo.avg_lat AS seller_lat,
    geo.avg_lng AS seller_lng
FROM dbo.olist_sellers_dataset AS s
LEFT JOIN dbo.vw_geolocation_dedup AS geo
    ON s.seller_zip_code_prefix = geo.zip_code_prefix;
GO


-- D

-- Joins olist_products_dataset with product_category_name_translation to expose product_category_name_english 
-- for reporting while keeping weight and dimensions for freight analysis.
-- Remember that the first row is the tittle. that´s why we have "COLUMN" FOR COLUMN JOIN.


CREATE OR ALTER VIEW dbo.vw_dim_product AS
SELECT
    p.product_id,
    ISNULL(
        NULLIF(LTRIM(RTRIM(t.column2)), ''),
        ISNULL(NULLIF(LTRIM(RTRIM(p.product_category_name)), ''), 'uncategorized')
    ) AS product_category_name_english,
    p.product_category_name AS product_category_name_pt,
    p.product_name_lenght,
    p.product_description_lenght,
    p.product_photos_qty,
    p.product_weight_g,
    p.product_length_cm,
    p.product_height_cm,
    p.product_width_cm
FROM dbo.olist_products_dataset AS p
LEFT JOIN dbo.product_category_name_translation AS t
    ON p.product_category_name = t.column1;
GO

-- AUDIT INTEGRITY AND RESULS

-- 1. Comprobar unicidad de llaves en dimensiones (todos los counts de duplicados deben ser 0)
SELECT 'vw_dim_orders' AS vista, COUNT(*) - COUNT(DISTINCT order_id) AS dup_keys FROM dbo.vw_dim_orders
UNION ALL
SELECT 'vw_dim_customer', COUNT(*) - COUNT(DISTINCT customer_unique_id) FROM dbo.vw_dim_customer
UNION ALL
SELECT 'vw_dim_seller', COUNT(*) - COUNT(DISTINCT seller_id) FROM dbo.vw_dim_seller
UNION ALL
SELECT 'vw_dim_product', COUNT(*) - COUNT(DISTINCT product_id) FROM dbo.vw_dim_product;

-- 2. Verificar totales de ítems y pagos frente a las tablas crudas
SELECT
    (SELECT SUM(CAST(price AS DECIMAL(14,2))) FROM dbo.olist_order_items_dataset) AS raw_price,
    (SELECT SUM(price) FROM dbo.vw_fact_order_items) AS clean_price,
    (SELECT SUM(CAST(freight_value AS DECIMAL(14,2))) FROM dbo.olist_order_items_dataset) AS raw_freight,
    (SELECT SUM(freight_value) FROM dbo.vw_fact_order_items) AS clean_freight,
    (SELECT SUM(CAST(payment_value AS DECIMAL(14,2))) FROM dbo.olist_order_payments_dataset) AS raw_payments,
    (SELECT SUM(payment_value) FROM dbo.vw_fact_order_payments) AS clean_payments;


