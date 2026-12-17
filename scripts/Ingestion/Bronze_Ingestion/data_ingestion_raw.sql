

---- CRM --------
-- Bulk insertion of data into bronze tables ------
-- 1. crm_cust_info
-- 2. crm_prd_info
-- 3. crm_sales_info

-- Making sure everyhing will be ingested as Text (VARCHAR) to avoid any data type issues.
EXEC sp_help 'Bronze.crm_cust_info';
EXEC sp_help 'Bronze.crm_prd_info';
EXEC sp_help 'Bronze.crm_sales_info';
 

-- bronze.crm_cust_info table -----
USE DataWarehouse;
GO

TRUNCATE TABLE bronze.crm_cust_info;

BULK INSERT bronze.crm_cust_info
FROM '/tmp/cust_info.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    ROWTERMINATOR = '0x0a'
);

SELECT COUNT(*) AS loaded_rows
FROM bronze.crm_cust_info;


-- bronze.crm_prd_info table 

TRUNCATE TABLE bronze.crm_prd_info;

BULK INSERT bronze.crm_prd_info
FROM '/tmp/prd_info.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    ROWTERMINATOR = '0x0a'
);

SELECT COUNT(*) AS loaded_rows
FROM bronze.crm_prd_info;



-- bronze.crm_sales_info table
TRUNCATE TABLE bronze.crm_sales_info;

BULK INSERT bronze.crm_sales_info
FROM '/tmp/sales_details.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    TABLOCK 
);

SELECT COUNT(*) AS loaded_rows
FROM bronze.crm_sales_info;


----------------------------
----------------------------



---- ERP -------
-- bulk insertion of data into bronze tables ------
-- 4. erp_cust
-- 5. erp_loc
-- 6. erp_px_cat

-- Making sure everyhing will be ingested as Text (VARCHAR) to avoid any data type issues.
EXEC sp_help 'Bronze.erp_cust';
EXEC sp_help 'Bronze.erp_loc';
EXEC sp_help 'Bronze.erp_px_cat';
GO

-- bronze.erp_cust table -----
USE DataWarehouse;
GO

bulk insert bronze.erp_cust
from '/tmp/cust_az12.csv'
with (
    fieldterminator = ',',
    firstrow = 2,
    tablock
);

SELECT COUNT(*) AS loaded_rows
FROM bronze.erp_cust;   



-- bronze.erp_loc table -----
bulk insert bronze.erp_loc
from '/tmp/loc_a101.csv'
with (
    fieldterminator = ',',
    firstrow = 2,
    tablock
);  

SELECT COUNT(*) AS loaded_rows
FROM bronze.erp_loc;


-- bronze.erp_px_cat table -----
bulk insert bronze.erp_px_cat
from '/tmp/px_cat_g1v2.csv'
with (
    fieldterminator = ',',
    firstrow = 2,   
    tablock
);      
SELECT COUNT(*) AS loaded_rows
FROM bronze.erp_px_cat;
