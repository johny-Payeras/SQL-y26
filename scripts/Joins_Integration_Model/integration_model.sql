
-- Creating integration Model
-- Getting to know the data in the bronze layer

-- CRM
SELECT TOP 10 * FROM datawarehouse.bronze.crm_cust_info;
SELECT TOP 1000 * FROM datawarehouse.bronze.crm_prd_info;
SELECT TOP 10 * FROM datawarehouse.bronze.crm_sales_info;

-- ERP
SELECT TOP 10 * FROM datawarehouse.bronze.erp_cust;
SELECT TOP 10 * FROM datawarehouse.bronze.erp_loc;
SELECT TOP 1000 * FROM datawarehouse.Bronze.erp_px_cat ;

SELECT TOP 200 * FROM datawarehouse.Bronze.erp_px_cat WHERE id = 'CO-RF-FR-R92B-58'; -- prd_key needs transformation to CO_RF this is telling prodcut category and location country
SELECT TOP 10 * FROM datawarehouse.bronze.erp_loc;
SELECT TOP 10 * FROM datawarehouse.bronze.crm_prd_info;





-- how to join the data from CRM and ERP

-- cmr_sales_info and crm_prd_info and crm_cust_info are the tree tables that will be joined on sls_prd_key = pr_id and sls_cust_id and cust_id respectively
SELECT *
FROM datawarehouse.bronze.crm_sales_info
LEFT JOIN datawarehouse.bronze.crm_prd_info ON crm_sales_info.sls_prd_key = crm_prd_info.prd_key
LEFT JOIN datawarehouse.bronze.crm_cust_info ON crm_sales_info.sls_cust_id = crm_cust_info.cst_key
WHERE crm_sales_info.sls_cust_id = 'AW00011000';

-- crm_cust_info and erp_cust are the two tables that we will join on cst_key and CID respectively

SELECT *
FROM datawarehouse.bronze.crm_cust_info
LEFT JOIN datawarehouse.bronze.erp_cust ON crm_cust_info.cst_key = erp_cust.cid
WHERE crm_cust_info.cst_key = 'AW00011000';


-- crm_prd_info and erp_px_cat are the two tables that we will join on prd_key and id respectively
SELECT TOP 100 *
FROM datawarehouse.bronze.crm_prd_info
left JOIN datawarehouse.Bronze.erp_px_cat ON crm_prd_info.prd_key = erp_px_cat.id
WHERE erp_px_cat.id IS NOT NULL

-- crm_cust info and erp_loc are the two tables that we will join on cst_key and cid respectively
SELECT *
FROM datawarehouse.bronze.crm_cust_info
LEFT JOIN datawarehouse.bronze.erp_loc ON crm_cust_info.cst_key = erp_loc.cid
WHERE crm_cust_info.cst_key = 'AW00011000'; 