/* 
Date: December 10 2026
User: Johny Payeras
Rol: Data Engineer
=====================
 Goal:
 1. Creating a Data warehouse 
 2. Creating 3 Schemas based on medallion architecture
 3. Creating tables for each schema and each source system
    Convention naming: source_system_table
    1. CRM tables:
        crm_cust_info:  Customer information from CRM
        crm_prd_info:   Product information from CRM
        crm_sales_info: Sales data from CRM
    2. ERP tables:
        erp_cust:   Customer data from ERP
        erp_loc:    Location details for product deliveries from ERP
        erp_px_cat: Product category details from ERP
=====================

Script to create a data warehouse with three schemas: 
Bronze, Silver, and Gold. 
Each schema represents a different stage in the data processing pipeline, 
following the medallion architecture pattern.
*/

-- Creating database for the data warehouse
CREATE DATABASE DataWarehouse;
GO
USE DataWarehouse;
GO
-- Schemas based on medallion architecture
CREATE SCHEMA Bronze;
GO
CREATE SCHEMA Silver;
GO
CREATE SCHEMA Gold;
GO

-------------------------------------------
--Creating tables for CRM source system in Bronze schema
-------------------------------------------

-- table crm_cust_info (Customer information from CRM system)
-- columns: cst_id	cst_key	cst_firstname	cst_lastname	cst_marital_status	cst_gndr	cst_create_date

DROP TABLE IF EXISTS Bronze.crm_cust_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'crm_cust_info')
BEGIN
    CREATE TABLE Bronze.crm_cust_info(
        cst_id VARCHAR(50),
        cst_key VARCHAR(50),
        cst_firstname VARCHAR(50),
        cst_lastname VARCHAR(50),
        cst_marital_status VARCHAR(50),
        cst_gndr VARCHAR(50),
        cst_create_date VARCHAR(50)
    );
END
GO
-- table: crm_prd_info (Product information from CRM system)
-- columns: prd_id	prd_key	prd_nm	prd_cost	prd_line	prd_start_dt	prd_end_dt
DROP TABLE IF EXISTS Bronze.crm_prd_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'crm_prd_info')
BEGIN
    CREATE TABLE Bronze.crm_prd_info(
        prd_id VARCHAR(50),
        prd_key VARCHAR(50),
        prd_nm VARCHAR(50),
        prd_cost VARCHAR(50),
        prd_line VARCHAR(50),
        prd_start_dt VARCHAR(50),
        prd_end_dt VARCHAR(50)
    );
END
GO
-- table crm_sales_info (Sales information from CRM system)
-- columns: sls_ord_num	sls_prd_key	sls_cust_id	sls_order_dt	sls_ship_dt	sls_due_dt	sls_sales	sls_quantity	sls_price
DROP TABLE IF EXISTS Bronze.crm_sales_info;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'crm_sales_info')
BEGIN
    CREATE TABLE Bronze.crm_sales_info(
        sls_ord_num VARCHAR(50),
        sls_prd_key VARCHAR(50),
        sls_cust_id VARCHAR(50),
        sls_order_dt VARCHAR(50),
        sls_ship_dt VARCHAR(50),
        sls_due_dt VARCHAR(50),
        sls_sales VARCHAR(50),
    sls_quantity VARCHAR(50),
    sls_price VARCHAR(50)
);
END 
GO



-------------------------------------------
--Creating tables for ERP source system in Bronze schema
-------------------------------------------

--table erp_cust (Customer information from ERP system)
--columns: CID	BDATE	GEN
DROP TABLE IF EXISTS Bronze.erp_cust;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'erp_cust')
BEGIN
    CREATE TABLE Bronze.erp_cust(
        CID VARCHAR(50),
        BDATE VARCHAR(50),
        GEN VARCHAR(50)
    );
END
GO

-- table erp_loc (Location information from ERP system)
-- columns: CID	,CNTRY
DROP table IF EXISTS Bronze.erp_loc;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'erp_loc')
BEGIN
    CREATE TABLE Bronze.erp_loc(
        CID VARCHAR(50),
        CNTRY VARCHAR(50)
    );
END
GO

-- table: erp_px_cat (Product category information from ERP system)
-- columns: ID	CAT	SUBCAT	MAINTENANCE
DROP TABLE IF EXISTS Bronze.erp_px_cat;
IF NOT EXISTS (SELECT * FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_SCHEMA = 'Bronze' AND TABLE_NAME = 'erp_px_cat')
BEGIN
    CREATE TABLE Bronze.erp_px_cat(
        ID VARCHAR(50),
        CAT VARCHAR(50),
        SUBCAT VARCHAR(50),
        MAINTENANCE VARCHAR(50)
    );
END
GO  
