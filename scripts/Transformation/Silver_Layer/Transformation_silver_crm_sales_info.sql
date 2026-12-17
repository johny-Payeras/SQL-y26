-- crm_sales_info.sql
-- Date: December 16, 2026
-- Author: Johny Payeras
-- Role: Data Engineer
-- Goal: Clean, standardize, and validate CRM sales data from Bronze for Silver.
--
-- Transformations:
-- 1. Order number and product key: Trim leading and trailing spaces.
-- 2. Customer key: Trim the source ID and prepend 'AW000'
--    (e.g., '12300' -> 'AW00012300'). Keep blank or missing IDs as NULL.
-- 3. Order, ship, and due dates: Trim the source text, treat blanks as NULL,
--    and convert YYYYMMDD to DATE using style 112.
--    Example: '20130415' -> '2013-04-15'. Invalid dates become NULL.
-- 4. Order-date filter: Keep rows with exactly eight characters in the
--    trimmed source order date. This checks length, not date validity.
-- 5. Unit price: Remove hidden carriage returns (CHAR(13)) and line feeds
--    (CHAR(10)) left by the CSV import, then trim surrounding spaces.
-- 6. Numeric fields: Convert price, quantity, and reported sales to
--    DECIMAL(12,2). Blank or nonnumeric values become NULL, not zero.
-- 7. Sales total: Recalculate as unit price * quantity when the reported
--    total is missing, nonpositive, or inconsistent and both inputs are valid.
--    Otherwise, keep a positive reported total if available; return NULL
--    when neither a usable reported total nor a calculation is available.



WITH formatting_crm_sales_info AS (
    SELECT
        TRIM(sls_ord_num) AS sls_ord_num,
        TRIM(sls_prd_key) AS sls_prd_key,
        CASE WHEN NULLIF(TRIM(sls_cust_id), '') IS NOT NULL
             THEN CONCAT('AW000', TRIM(sls_cust_id))
        END AS sls_cust_id,
        TRY_CONVERT(date, NULLIF(TRIM(sls_order_dt), ''), 112) AS sls_order_dt,
        TRY_CONVERT(date, NULLIF(TRIM(sls_ship_dt),  ''), 112) AS sls_ship_dt,
        TRY_CONVERT(date, NULLIF(TRIM(sls_due_dt),   ''), 112) AS sls_due_dt,

        TRY_CONVERT(decimal(12,2),
        NULLIF(TRIM(REPLACE(REPLACE(sls_price, CHAR(13), ''), CHAR(10), '')), '')) AS sls_price,

        TRY_CONVERT(decimal(12,2),
        NULLIF(TRIM(REPLACE(REPLACE(sls_price, CHAR(13), ''), CHAR(10), '')), '')) AS sls_quantity,      

        TRY_CONVERT(decimal(12,2),
        NULLIF(TRIM(REPLACE(REPLACE(sls_price, CHAR(13), ''), CHAR(10), '')), '')) AS sls_sales

 
    FROM DataWarehouse.Bronze.crm_sales_info
    WHERE LEN(TRIM(sls_order_dt)) = 8 
)



INSERT INTO DataWarehouse.Silver.crm_sales_info(
        sls_ord_num,
        sls_prd_key,
        sls_cust_id,
        sls_order_dt,
        sls_ship_dt,
        sls_due_dt,
        sls_sales,
        sls_quantity,
        sls_price
)

SELECT
    sls_ord_num,
    sls_prd_key,
    sls_cust_id,
    sls_order_dt,
    sls_ship_dt,
    sls_due_dt,
    CASE
        WHEN sls_price IS NOT NULL AND sls_quantity IS NOT NULL
             AND (sls_sales IS NULL OR sls_sales <= 0
                  OR sls_sales <> sls_price * sls_quantity)
            THEN sls_price * sls_quantity
        WHEN sls_sales > 0 THEN sls_sales
        ELSE NULL
    END AS sls_sales,
    sls_quantity,
    sls_price
FROM formatting_crm_sales_info
WHERE sls_order_dt < sls_ship_dt
AND sls_order_dt < sls_due_dt