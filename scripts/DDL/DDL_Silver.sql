-- DDL Silver

/* 
Date: December 14 2026
User: Johny Payeras
Rol: Data Engineer
=====================
Goal
1. Creating silver layer by applying transformations to the Silver layer tables.
        
=====================

*/

-- Using existing database DataWarehouse
USE DataWarehouse;
GO


-------------------------------------------
--Creating tables for CRM source system in Silver schema
-------------------------------------------

-- table crm_cust_info (Customer information from CRM system)
-- columns: cst_id	cst_key	cst_firstname	cst_lastname	cst_marital_status	cst_gndr	cst_create_date

--SELECT TOP 10 * FROM DataWarehouse.Silver.crm_cust_info;
DROP TABLE IF EXISTS silver.crm_cust_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'crm_cust_info')
BEGIN
    CREATE TABLE silver.crm_cust_info(
        cst_id INT ,
        cst_key VARCHAR(50),
        cst_firstname VARCHAR(50),
        cst_lastname VARCHAR(50),
        cst_marital_status VARCHAR(50),
        cst_gndr VARCHAR(50),
        cst_create_date DATE,
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END
GO
-- table: crm_prd_info (Product information from CRM system)
-- columns: prd_id	prd_key	prd_nm	prd_cost	prd_line	prd_start_dt	prd_end_dt
--SELECT TOP 10 * FROM DataWarehouse.Silver.crm_prd_info;
DROP TABLE IF EXISTS silver.crm_prd_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'crm_prd_info')
BEGIN
    CREATE TABLE silver.crm_prd_info(
        prd_id INT,
        cat_id VARCHAR(50),
        prd_key VARCHAR(50),
        prd_nm VARCHAR(50),
        prd_cost INT,
        prd_line VARCHAR(50),
        prd_start_dt DATE,
        prd_end_dt DATE,
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END
GO
-- table crm_sales_info (Sales information from CRM system)
-- columns: sls_ord_num	sls_prd_key	sls_cust_id	sls_order_dt	sls_ship_dt	sls_due_dt	sls_sales	sls_quantity	sls_price
--SELECT TOP 10 * FROM datawarehouse.Silver.crm_sales_info;
DROP TABLE IF EXISTS silver.crm_sales_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'crm_sales_info')
BEGIN
    CREATE TABLE silver.crm_sales_info(
        sls_ord_num VARCHAR(50),
        sls_prd_key VARCHAR(50),
        sls_cust_id VARCHAR(50),
        sls_order_dt DATE,
        sls_ship_dt DATE,
        sls_due_dt DATE,
        sls_sales DECIMAL(12,2),
        sls_quantity INT,
        sls_price DECIMAL(12,2),
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END 
GO



-------------------------------------------
--Creating tables for ERP source system in Silver schema
-------------------------------------------

--table erp_cust (Customer information from ERP system)
--columns: CID	BDATE	GEN
DROP TABLE IF EXISTS silver.erp_cust;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'erp_cust')
BEGIN
    CREATE TABLE silver.erp_cust(
        CID VARCHAR(50),
        BDATE DATE,
        GEN VARCHAR(50),
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END
GO

-- table erp_loc (Location information from ERP system)
-- columns: CID	,CNTRY
DROP table IF EXISTS silver.erp_loc;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'erp_loc')
BEGIN
    CREATE TABLE silver.erp_loc(
        CID VARCHAR(50),
        CNTRY VARCHAR(50),
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END
GO

-- table: erp_px_cat (Product category information from ERP system)
-- columns: ID	CAT	SUBCAT	MAINTENANCE
DROP TABLE IF EXISTS silver.erp_px_cat;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Silver' AND TABLE_NAME = 'erp_px_cat')
BEGIN
    CREATE TABLE silver.erp_px_cat(
        ID VARCHAR(50),
        CAT VARCHAR(50),
        SUBCAT VARCHAR(50),
        MAINTENANCE VARCHAR(50),
        dwh_create_date DATETIME DEFAULT GETDATE()
    );
END
GO  

