
CREATE OR ALTER VIEW gold.fact_sales AS 

SELECT 

    csi.sls_ord_num AS 'order_number',

    dp.product_number, -- csi.sls_prd_key
    dc.customer_number, -- csi.sls_cust_id

    csi.sls_order_dt AS 'order_date',
    csi.sls_ship_dt  AS 'ship_date',
    csi.sls_due_dt AS 'due_date',

    csi.sls_sales AS 'total_sales',
    csi.sls_quantity AS 'quantity',
    csi.sls_price AS 'price'
    
    
FROM DataWarehouse.Silver.crm_sales_info csi
LEFT JOIN DataWarehouse.Gold.dim_products dp ON dp.product_number = csi.sls_prd_key
LEFT JOIN DataWarehouse.Gold.dim_customers dc ON dc.customer_number = csi.sls_cust_id


/*
SELECT TOP 1 * FROM DataWarehouse.Silver.crm_sales_info
SELECT TOP 1 * FROM DataWarehouse.Gold.dim_products
SELECT TOP 1 * FROM DataWarehouse.Gold.dim_customers

SELECT TOP 1 * FROM DataWarehouse.Silver.crm_sales_info
SELECT TOP 1 * FROM DataWarehouse.Silver.crm_prd_info
SELECT TOP 1 * FROM DataWarehouse.Silver.crm_cust_info
*/