


CREATE OR ALTER VIEW gold.dim_customers AS

SELECT 
    ROW_NUMBER() OVER (ORDER BY cci.cst_id) AS 'customer_key', -- surgate key
    cci.cst_id AS 'customer_id',
    cci.cst_key AS 'customer_number',
    cci.cst_firstname AS 'fisrt_name',
    cci.cst_lastname AS 'last_name',
    cci.cst_marital_status AS 'marital_status',
        CASE 
        WHEN cci.cst_gndr !='NA' THEN cci.cst_gndr
        ELSE COALESCE(ec.GEN,'NA') 
    END AS 'gender',
        el.CNTRY AS 'country',
    ec.BDATE AS 'birthdate',
    cci.cst_create_date AS 'create_date'


FROM DataWarehouse.Silver.crm_cust_info cci
LEFT JOIN DataWarehouse.Silver.erp_loc el ON el.CID = cci.cst_key
LEFT JOIN DataWarehouse.Silver.erp_cust ec ON ec.CID =cci.cst_key

