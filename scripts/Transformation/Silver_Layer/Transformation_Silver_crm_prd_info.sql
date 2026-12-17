--Silver_crm_prd_info_Transformations.sql

-- crm_prd_info.sql--
-- Date: December 15, 2026
-- Author: Johny Payeras | Data Engineer
-- Goal: Clean and standardize CRM product history from Bronze to Silver.
-- Transformations:
-- 1. Trim the source key. Split CO-RF-FR-R92B-58 into
--    cat_id = CO_RF and prd_key = FR-R92B-58.
-- 2. Convert product cost to INT; default NULL or blank to 0.
-- 3. Trim and uppercase product-line codes, then map to labels.
--    Missing or unmapped codes become NA.
-- 4. Remove CSV line breaks and parse start dates as DATE (YYYY-MM-DD).
-- 5. End each version one day before the next version starts.
--    Leave the current version's end date NULL.
USE DataWarehouse;
GO

INSERT INTO Silver.crm_prd_info(

    prd_id,
    cat_id,
    prd_key,
    prd_nm,
    prd_cost,
    prd_line,
    prd_start_dt,
    prd_end_dt
    
)
SELECT 
      prd_id
      ,REPLACE(SUBSTRING(prd_key, 1,5),'-','_') AS cat_id
      ,SUBSTRING(prd_key, 7, LEN(prd_key)) AS prd_key
      ,prd_nm
      ,ISNULL(prd_cost, 0) AS prd_cost

      ,CASE 
        WHEN UPPER(TRIM(prd_line)) = 'M' THEN 'Mountain'
        WHEN UPPER(TRIM(prd_line)) = 'R' THEN 'Road'
        WHEN UPPER(TRIM(prd_line)) = 'S' THEN 'Other Sales'
        WHEN UPPER(TRIM(prd_line)) = 'T' THEN 'Touring'
        ELSE 'NA' END AS 'prd_line'

      ,prd_start_dt
      ,LEAD (TRY_CONVERT(DATE,NULLIF(TRIM(REPLACE(REPLACE(prd_start_dt,CHAR(13), ''), CHAR(10), '')), ''), 23)) OVER (PARTITION BY prd_key ORDER BY TRY_CONVERT(DATE,NULLIF(TRIM(REPLACE(REPLACE(prd_start_dt,CHAR(13), ''), CHAR(10), '')), ''), 23)) AS 'prd_end_dt'
  FROM DataWarehouse.Bronze.crm_prd_info

  --WHERE t.cat_id = 'CO_CS'

--  SELECT TOP 1000 * FROM DataWarehouse.Bronze.erp_px_cat
--SELECT TOP 10 * FROM DataWarehouse.Bronze.crm_sales_info
--SELECT * FROM Silver.crm_prd_info