-- Store Procedure to ingest all silver tables data

CREATE OR ALTER PROCEDURE silver.load_silver_tables AS
BEGIN

DECLARE @start_time datetime;
DECLARE @end_time datetime;

BEGIN TRY
SET @start_time = GETDATE();

-- Ingest all data to silver tables

    ------- 1
    TRUNCATE TABLE DataWarehouse.Silver.crm_prd_info;

    PRINT '>> TRUNCATING  & INSERTING DataWarehouse.Silver.crm_prd_info'
    INSERT INTO DataWarehouse.Silver.crm_prd_info(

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
        ,REPLACE(SUBSTRING(prd_key, 1,5),'_','-') AS cat_id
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
    
set @end_time = GETDATE();
PRINT 'Silver.crm_prd_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';
    ----------- 2

set @start_time = GETDATE();
    TRUNCATE TABLE DataWarehouse.Silver.crm_cust_info
    PRINT '>> TRUNCATING & INSERTING DataWarehouse.Silver.crm_cust_info';
    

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

set @end_time = GETDATE();
PRINT 'Silver.crm_cust_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

    ------- 3

SET @start_time = GETDATE()
    TRUNCATE TABLE DataWarehouse.Silver.crm_sales_info;
    PRINT '>> TRUNCATING & INSERTING  DataWarehouse.Silver.crm_sales_info'
    

    ;WITH formatting_crm_sales_info AS (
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

set @end_time = GETDATE();
PRINT 'Silver.crm_sales_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

    ----------4
SET @start_time = GETDATE()
    TRUNCATE TABLE DataWarehouse.Silver.erp_cust;

    PRINT '>> TRUNCATING & INSERTING DataWarehouse.Silver.erp_cust'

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

set @end_time = GETDATE();
PRINT 'Silver.erp_cust load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

    -------- 5

SET @start_time = GETDATE()
    TRUNCATE TABLE DataWarehouse.Silver.erp_loc;


    PRINT '>> TRUNCATING & INSERTING DataWarehouse.Silver.erp_loc'

    INSERT INTO DataWarehouse.Silver.erp_loc (
        CID,
        CNTRY
    )

    -- erp_loc

    SELECT 
        CONCAT(SUBSTRING(CID,1,2), SUBSTRING(CID,4,10)) AS  CID -- AW00015584
        ,CASE 
            WHEN UPPER(TRIM(CNTRY)) LIKE '%US%' THEN 'UNITED STATES'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%USA %' THEN 'UNITED STATES'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%FRANCE%' THEN 'FRANCE'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%DE%' THEN 'GERMANY'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%AUSTRALIA%' THEN 'AUSTRALIA'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%CANADA%' THEN 'CANADA'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%UNITED KINGDOM%' THEN 'UNITED KINGDOM'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%GERMANY%' THEN 'GERMANY'
            WHEN UPPER(TRIM(CNTRY)) LIKE '%UNITED STATES%' THEN 'UNITED STATES'
        ELSE 'NA'
        END AS 'CNTRY'
    FROM DataWarehouse.Bronze.erp_loc

set @end_time = GETDATE();
PRINT 'Silver.erp_loc load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';
    --------- 6

SET @start_time = GETDATE()
    TRUNCATE TABLE DataWarehouse.Silver.erp_px_cat;


    PRINT '>> TRUNCATING & INSERTING DataWarehouse.Silver.erp_px_cat'

    INSERT INTO DataWarehouse.Silver.erp_px_cat (
        ID,
        CAT,
        SUBCAT,
        MAINTENANCE
    )
    SELECT 
        CONCAT(SUBSTRING(TRIM(ID),1,2),REPLACE(TRIM(SUBSTRING(ID,3,1)),TRIM(SUBSTRING(ID,3,1)),'-'),SUBSTRING(TRIM(ID),4,LEN(ID))) AS 'ID'-- prd_key from silver.crm_prd_info
        ,TRIM(CAT) AS 'CAT'
        ,TRIM(SUBCAT) AS 'SUBCAT'
        ,CASE 
        WHEN UPPER(TRIM(MAINTENANCE)) LIKE '%NO%' THEN 'NO'
        WHEN UPPER(TRIM(MAINTENANCE)) LIKE '%N%' THEN 'NO'
        WHEN UPPER(TRIM(MAINTENANCE)) LIKE '%YES%' THEN 'YES'
        WHEN UPPER(TRIM(MAINTENANCE)) LIKE '%Y%' THEN 'YES'
    ELSE UPPER(TRIM(MAINTENANCE))
    END AS 'MAINTENANCE'

    FROM DataWarehouse.Bronze.erp_px_cat
    

SET @end_time = GETDATE();
PRINT 'Silver.erp_px_cat load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

END TRY
BEGIN CATCH
    PRINT ERROR_MESSAGE();
    THROW;
END CATCH
END;
GO

