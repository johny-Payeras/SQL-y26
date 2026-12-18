# SQL-y26 · Retail Sales Data Warehouse

**Which product categories appear in the most orders?** Explore that question with six CRM and ERP extracts, two SQL Server batch loads and a **Kimball star schema** for SQL and Power BI.

Start with the [sample query](#which-product-categories-appear-in-the-most-orders), trace a product through the [data catalog](docs/data_catalog.md#trace-a-customer-and-product), or [run the pipeline locally](#run-locally) with your own extracts.

**[Data catalog](docs/data_catalog.md)** · [Architecture](#architecture) · [Sales data mart](#sales-data-mart) · [Run locally](#run-locally) · [Quality checks](#quality-checks)

## Architecture

![CRM and ERP files flow through Bronze, Silver and Gold in SQL Server to Power BI and SQL reports](./Diagrams/architecture.png)

[Full-size diagram](./Diagrams/architecture.png) · [Editable draw.io original](Diagrams/Arquitecture_Diagram.drawio) · [Data flow and integration model](Diagrams/Data_Flow_Diagram.drawio) · [Implemented lineage](docs/data_catalog.md#source-to-report)

The original diagram shows the overall retail architecture. In this sales project, **CRM supplies customers, products and sales**. **ERP adds customer demographics, locations and product categories**.

### From source files to reports

The warehouse runs on **SQL Server 2022 in Docker on macOS**. Each Medallion layer has its own schema in the `DataWarehouse` database.

| Stage | What happens | Output |
| --- | --- | --- |
| File transfer | A macOS `launchd` job copies the six CSV files into the SQL Server container at 08:00 local time. The SQL loads run separately. | Six files in `/tmp` |
| [Bronze](docs/data_catalog.md#bronze) | A stored procedure truncates each table and uses `BULK INSERT` to load the source fields as text. | Six raw tables |
| [Silver](docs/data_catalog.md#silver) | A second procedure rebuilds the tables, ranks customer records, splits product keys, standardizes ERP identifiers and validates sales dates. | Six typed, source-aligned tables |
| [Gold](docs/data_catalog.md#gold-sales-data-mart) | Views integrate CRM and ERP attributes and resolve sales lines against current customers and products. | Two dimensions and one transaction fact |

**Follow one product through the pipeline.** A CRM product key such as `CO-RF-FR-R92B-58` contains two identifiers. Silver extracts category `CO-RF` and product number `FR-R92B-58`. It also converts the ERP category code `CO_RF` to `CO-RF`. Gold can now attach the ERP category to the product and match the product to a CRM sale using `FR-R92B-58`. The [join guide](docs/data_catalog.md#join-guide) traces the customer keys the same way.

## Sales data mart

The central fact records sales details. An order may contain multiple lines, so counting rows and counting orders answer different questions.

| Gold view | Intended grain | Relationship |
| --- | --- | --- |
| [`fact_sales`](docs/data_catalog.md#goldfact_sales) | One row per accepted sales line | Carries `customer_number`, `product_number`, order dates and measures |
| [`dim_customers`](docs/data_catalog.md#golddim_customers) | One row per current customer | Joins on `customer_number` and adds ERP demographics and country |
| [`dim_products`](docs/data_catalog.md#golddim_products) | One row per current product | Joins on `product_number` and adds ERP category and subcategory |

Gold exposes **Type 1 current attributes**. An old order therefore appears under the product's current classification. For Power BI, use the business numbers above for one-to-many relationships from each dimension to the fact after checking uniqueness. The generated `customer_key` and `product_key` values can change across refreshes.

### Which product categories appear in the most orders?

This query counts distinct orders alongside sales lines. A single order can appear in several categories, so adding the category order counts would overstate the number of unique orders.

```sql
SELECT
    COALESCE(p.category, 'Unclassified') AS category,
    COUNT(DISTINCT f.order_number) AS orders,
    COUNT_BIG(*) AS sales_lines
FROM Gold.fact_sales AS f
LEFT JOIN Gold.dim_products AS p
    ON p.product_number = f.product_number
WHERE NULLIF(TRIM(f.order_number), '') IS NOT NULL
GROUP BY COALESCE(p.category, 'Unclassified')
ORDER BY orders DESC, category;
```

Try changing the grouping from category to product line. Then explore the [sales metrics](docs/data_catalog.md#sales-metrics) and use the [validation queries](docs/data_catalog.md#acceptance-checks) to see how the source values reach the mart.

## Run locally

To follow along, use a SQL Server 2022 container, a SQL client that supports `GO` and your own six CSV extracts. The [file inventory](docs/data_catalog.md#bronze) shows the file names, field order and container paths.

Use a fresh development instance for this walkthrough. The setup scripts recreate tables, and each refresh replaces the Bronze and Silver data.

1. **Stage the files.** Use `docker cp` for each file in the [inventory](docs/data_catalog.md#bronze). For example, from your extracts folder run `docker cp source_crm/cust_info.csv sqlbootcamp:/tmp/cust_info.csv`. Replace `sqlbootcamp` with your container name, and use lowercase destination names for the ERP files.
2. **Create the warehouse.** Run [DDL_Bronze.sql](scripts/DDL/DDL_Bronze.sql) to create `DataWarehouse`, its three schemas and the Bronze tables. Run [DDL_Silver.sql](scripts/DDL/DDL_Silver.sql) next.
3. **Define the loaders.** Select `DataWarehouse` in your SQL client. On a fresh installation, replace the opening `ALTER PROCEDURE` in the [Bronze script](scripts/Ingestion/Bronze_Ingestion/Script_Store_Procedure_Bronze_Layer.sql) with `CREATE OR ALTER PROCEDURE` in the query editor before running it. Then run the [Silver script](scripts/Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql).
4. **Load Bronze, then Silver.** Run each command after the preceding step succeeds.

   ```sql
   USE DataWarehouse;
   GO
   EXEC Bronze.sp_load_bronze_tables;
   GO
   EXEC Silver.load_silver_tables;
   GO
   ```

5. **Build the sales mart.** In `DataWarehouse`, define [customers](docs/data_catalog.md#golddim_customers) and [products](docs/data_catalog.md#golddim_products) first, then [sales](docs/data_catalog.md#goldfact_sales). The [join guide](docs/data_catalog.md#join-guide) shows how the views fit together.
6. **Validate the batch.** Run the [acceptance checks](docs/data_catalog.md#acceptance-checks) before querying the mart or refreshing a Power BI model.

For later refreshes, replace the six files, execute the two loaders in order and repeat the checks. The Gold views read Silver at query time.

## Quality checks

The project uses **Spec-Driven Development (SDD)**. The [architecture specification](docs/data_catalog.md#architecture-and-lineage) describes the loading and modeling rules. The [data catalog](docs/data_catalog.md) maps those rules to the SQL, documents all 101 columns and compares [design decisions with the implemented rules](docs/data_catalog.md#specification-and-gaps).

| Check | What to verify |
| --- | --- |
| [A1 · Batch coverage](docs/data_catalog.md#a1-batch-coverage) | Bronze matches the delivered files and Silver retains the expected rows after filtering. |
| [A2 · Measure lineage](docs/data_catalog.md#a2-measure-lineage) | Quantity, price and sales reconcile to independent source fields. |
| [A3 · Key uniqueness](docs/data_catalog.md#a3-key-uniqueness) | ERP lookup keys and Gold business numbers are present and unique. |
| [A4 · Fact coverage](docs/data_catalog.md#a4-fact-coverage) | Dimension joins preserve line counts and resolve customer and product numbers. |
| [A5 · Country mapping](docs/data_catalog.md#a5-country-mapping) | Australian source records retain their country in Silver. |

Explore the [Silver transformation scripts](scripts/Transformation/Silver_Layer/) to see the rules for each source table alongside the [column definitions](docs/data_catalog.md#silver).

## Make it your own

Fork the project and try adding a date dimension. Which date would you use to compare ordering patterns with shipping activity? Share your approach or suggest another analysis in [GitHub Issues](https://github.com/johny-Payeras/SQL-y26/issues).

---

**Johny Payeras** · [MIT License](LICENSE)
