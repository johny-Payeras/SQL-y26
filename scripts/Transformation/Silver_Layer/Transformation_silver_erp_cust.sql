
-- Silver.erp_cust.sql

--Date 16 december 2026
-- user Johny Payeras
-- Role Data Enginner
-- Source: DataWarehouse.Bronze.erp_cust
-- Goal: Standardize ERP customer IDs, birth dates, and gender values.
--
-- Transformations:
-- 1. CID: Remove the first 3 characters to align the ERP customer ID
--    with the CRM customer key. Example: NASAW00011000 -> AW00011000.
-- 2. BDATE: Convert the source value to DATE and set future dates to NULL.
-- 3. GEN: Trim spaces and uppercase the source value. Map female values
--    to FEMALE, male values to MALE, and missing/unknown values to NA.


INSERT INTO DataWarehouse.Silver.erp_cust(
    CID,
    BDATE,
    GEN

)

SELECT
    REPLACE(SUBSTRING(CID,1,3),SUBSTRING(CID,1,3),SUBSTRING(CID,4,LEN(CID))) AS CID,
    
    CASE 
        WHEN CAST(CAST(BDATE AS VARCHAR)AS DATE)  >= GETDATE() THEN NULL
        ELSE CAST(CAST(BDATE AS VARCHAR)AS DATE) 
        END AS BDATE,
    CASE 
        WHEN UPPER(TRIM(GEN)) LIKE '%F%' THEN 'FEMALE'
        WHEN UPPER(TRIM(GEN)) LIKE '%M%' THEN 'MALE'
ELSE 'NA'
END AS 'GEN'

  FROM DataWarehouse.Bronze.erp_cust



