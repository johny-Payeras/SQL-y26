

-- crm_cust_info --

-- Date: December 14 2026
-- User: Johny Payeras
-- Rol: Data Engineer
-- Goal: Creating silver layer by applying transformations to the bronze layer tables.
-- Transformations:
--  1. Remove duplicates based on cst_id, keeping the most recent record based on cst_create_date.
--  2. Trim unwanted spaces from cst_firstname and cst_lastname columns.


-- Tests ----------------------------------------------------------
/*
SELECT cst_id, COUNT(*) AS count
FROM bronze.crm_cust_info
GROUP BY cst_id
HAVING COUNT(*) > 1
OR cst_id IS NULL;


SELECT *
FROM bronze.crm_cust_info
WHERE cst_id ='29473'

-- Check unwanted spaces

--SELECT top 10 * FROM bronze.crm_cust_info

SELECT cst_firstname, cst_lastname
FROM bronze.crm_cust_info
WHERE cst_firstname != TRIM(cst_firstname) or cst_lastname != TRIM(cst_lastname)

-- only 3 values Null, F and M
SELECT DISTINCT(cst_gndr)  -- cst_marital_status
FROM bronze.crm_cust_info

*/


INSERT INTO DataWarehouse.Silver.crm_cust_info (
    cst_id,
    cst_key,
    cst_firstname,
    cst_lastname,
    cst_marital_status,
    cst_gndr,
    cst_create_date

)

SELECT 
cst_id,
cst_key,
TRIM(cst_firstname) AS cst_firstname,
TRIM(cst_lastname) AS cst_lastname,
CASE
    WHEN UPPER(TRIM(cst_marital_status)) = 'M' THEN 'Married'
    WHEN UPPER(TRIM(cst_marital_status)) = 'S' THEN 'Single'
    ELSE 'NA'
    END AS cst_marital_status,

CASE
    WHEN UPPER(TRIM(cst_gndr)) = 'F' THEN 'Female'
    WHEN UPPER(TRIM(cst_gndr)) = 'M' THEN 'Male'
    ELSE 'NA'
    END AS cst_gndr,
TRY_CONVERT(DATE,NULLIF(TRIM(REPLACE(REPLACE(cst_create_date,CHAR(13), ''), CHAR(10), '')), ''), 23) AS cst_create_date

FROM (
    SELECT 
    ROW_NUMBER() OVER (PARTITION BY cst_id ORDER BY cst_create_date DESC) AS row_num, *
    FROM bronze.crm_cust_info
    )t
WHERE t.row_num = 1 
AND t.cst_id IS NOT NULL



