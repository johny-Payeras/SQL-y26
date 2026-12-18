
CREATE OR ALTER VIEW gold.dim_products AS 

SELECT 
    ROW_NUMBER() OVER(ORDER BY cpi.prd_start_dt, cpi.prd_key) AS 'product_key',
    cpi.prd_id AS 'product_id',
  
    cpi.prd_key AS 'product_number',
    cpi.prd_nm AS 'product_name',
    cpi.prd_line AS 'product_line',

    cpi.cat_id AS 'category_id',
    epc.CAT AS 'category',
    epc.SUBCAT AS 'subcategory',
    epc.MAINTENANCE AS 'maintenance',

    cpi.prd_cost AS 'product_cost',
    cpi.prd_start_dt AS 'prodcut_start_date'



FROM DataWarehouse.Silver.crm_prd_info cpi
LEFT JOIN DataWarehouse.Silver.erp_px_cat epc ON epc.ID = cpi.cat_id

WHERE cpi.prd_end_dt IS NULL -- Exclude historical data only current

