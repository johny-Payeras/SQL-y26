SET ANSI_NULLS ON
GO
SET QUOTED_IDENTIFIER ON
GO
ALTER   PROCEDURE [Bronze].[sp_load_bronze_tables] AS
BEGIN

DECLARE @start_time DATETIME;
DECLARE @end_time DATETIME;


BEGIN TRY


set @start_time = GETDATE();
TRUNCATE TABLE bronze.crm_cust_info;

BULK INSERT bronze.crm_cust_info
FROM '/tmp/cust_info.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    ROWTERMINATOR = '0x0a'
);

set @end_time = GETDATE();
PRINT 'crm_cust_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';


-- bronze.crm_prd_info table 
set @start_time = GETDATE();
TRUNCATE TABLE bronze.crm_prd_info;

BULK INSERT bronze.crm_prd_info
FROM '/tmp/prd_info.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    ROWTERMINATOR = '0x0a'
);

set @end_time = GETDATE();
PRINT 'crm_prd_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';


-- bronze.crm_sales_info table
set @start_time = GETDATE();
TRUNCATE TABLE bronze.crm_sales_info;

BULK INSERT bronze.crm_sales_info
FROM '/tmp/sales_details.csv'
WITH (
    FIELDTERMINATOR = ',',
    FIRSTROW = 2,
    TABLOCK 
);
set @end_time = GETDATE();
PRINT 'crm_sales_info load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

----------------------------
----------------------------


---- ERP -------
-- bulk insertion of data into bronze tables ------
-- 4. erp_cust
-- 5. erp_loc
-- 6. erp_px_cat

-- bronze.erp_cust table -----
set @start_time = GETDATE();
truncate table bronze.erp_cust;
bulk insert bronze.erp_cust
from '/tmp/cust_az12.csv'
with (
    fieldterminator = ',',
    firstrow = 2,
    tablock
);

set @end_time = GETDATE();
PRINT 'erp_cust load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';


-- bronze.erp_loc table -----
set @start_time = GETDATE();
truncate table bronze.erp_loc;
bulk insert bronze.erp_loc
from '/tmp/loc_a101.csv'
with (
    fieldterminator = ',',
    firstrow = 2,
    tablock
);  
set @end_time = GETDATE();
PRINT 'erp_loc load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';


-- bronze.erp_px_cat table -----
set @start_time = GETDATE();
truncate table bronze.erp_px_cat;
bulk insert bronze.erp_px_cat
from '/tmp/px_cat_g1v2.csv'
with (
    fieldterminator = ',',
    firstrow = 2,   
    tablock
);      

set @end_time = GETDATE();
PRINT 'erp_px_cat load time: ' + CAST(DATEDIFF(SECOND, @start_time, @end_time) AS VARCHAR(10)) + ' seconds';

END TRY 
BEGIN CATCH

    DECLARE @ErrorMessage NVARCHAR(4000);
    DECLARE @ErrorSeverity INT;
    DECLARE @ErrorState INT;

    SELECT 
        @ErrorMessage = ERROR_MESSAGE(),
        @ErrorSeverity = ERROR_SEVERITY(),
        @ErrorState = ERROR_STATE();

    RAISERROR (@ErrorMessage, @ErrorSeverity, @ErrorState); 

END CATCH


END

GO
