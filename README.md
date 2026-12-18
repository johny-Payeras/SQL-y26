# SQL-y26 · Retail Sales Data Warehouse

This project brings six CRM and ERP extracts into a SQL Server warehouse so analysts can explore orders by customer, product and date. It follows a sale from a CSV file through two batch loads to a **Kimball star schema** for SQL analysis and Power BI.

**[Data catalog](docs/data_catalog.md)** · [Architecture](#architecture) · [Sales data mart](#sales-data-mart) · [Run locally](#run-locally) · [Quality checks](#quality-checks)

## Architecture

[![Original Medallion architecture showing CRM and ERP files flowing through Bronze, Silver and Gold in SQL Server to reporting tools](Diagrams/architecture.png)](Diagrams/architecture.png)

[Editable draw.io original](Diagrams/Arquitecture_Diagram.drawio) · [Data flow and integration model](Diagrams/Data_Flow_Diagram.drawio) · [Implemented lineage](docs/data_catalog.md#source-to-report)

The original diagram illustrates a retail design with ERP sales and inventory. In this implementation, **CRM supplies customers, products and sales**. **ERP supplies demographics, locations and product classifications**. The six extracts contain no inventory feed.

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
| [`fact_sales`](Ingestion/Gold_Ingestion/fact_sales.sql) | One row per accepted sales line | Carries `customer_number`, `product_number`, order dates and measures |
| [`dim_customers`](Ingestion/Gold_Ingestion/dim_customers.sql) | One row per current customer | Joins on `customer_number` and adds ERP demographics and country |
| [`dim_products`](Ingestion/Gold_Ingestion/dim_products.sql) | One row per current product | Joins on `product_number` and adds ERP category and subcategory |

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

> [!WARNING]
> **Reporting limitations.** The Silver procedure currently reads price into the quantity and sales calculations. Its country mapping also matches `US` inside `AUSTRALIA`. Validate these fields before reporting units, sales amounts or country breakdowns. The catalog includes a [worked sales example](docs/data_catalog.md#sales-calculation) and [validation SQL](docs/data_catalog.md#acceptance-checks).

## Run locally

Use a running SQL Server 2022 container, a SQL client that supports `GO`, and the six source CSVs. The repository's `datasets/` directory is a placeholder. The [file inventory](docs/data_catalog.md#bronze) lists the required names, field order and container paths.

> [!CAUTION]
> Start with a fresh development database. The DDL scripts drop and recreate tables, and both loaders truncate their targets. A failed refresh can leave a partially loaded batch.

1. **Stage the files.** Follow the [Docker copy commands](docs/constitution.md#extraction) to copy the extracts into `/tmp` and verify all six paths. The example container is named `sqlbootcamp`.
2. **Create the warehouse.** Run [DDL_Bronze.sql](DDL/DDL_Bronze.sql) to create `DataWarehouse`, its three schemas and the Bronze tables. Run [DDL_Silver.sql](DDL/DDL_Silver.sql) next.
3. **Define the loaders.** Select `DataWarehouse` in your SQL client. On a fresh installation, replace the opening `ALTER PROCEDURE` in the [Bronze script](Ingestion/Bronze_Ingestion/Script_Store_Procedure_Bronze_Layer.sql) with `CREATE OR ALTER PROCEDURE` in the query editor before running it. Then run the [Silver script](Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql).
4. **Load Bronze, then Silver.** Run each command after the preceding step succeeds.

   ```sql
   USE DataWarehouse;
   GO
   EXEC Bronze.sp_load_bronze_tables;
   GO
   EXEC Silver.load_silver_tables;
   GO
   ```

5. **Create the views.** Run [dim_customers.sql](Ingestion/Gold_Ingestion/dim_customers.sql) and [dim_products.sql](Ingestion/Gold_Ingestion/dim_products.sql) first, then [fact_sales.sql](Ingestion/Gold_Ingestion/fact_sales.sql). Run each file separately in `DataWarehouse`.
6. **Validate the batch.** Run the [acceptance checks](docs/data_catalog.md#acceptance-checks) before querying the mart or refreshing a Power BI model.

For later refreshes, replace the six files, execute the two loaders in order and repeat the checks. The Gold views read Silver at query time.

## Quality checks

The project uses **Spec-Driven Development (SDD)**. The [project constitution](docs/constitution.md) sets the loading and modeling rules. The [data catalog](docs/data_catalog.md) maps those rules to the SQL, documents all 101 columns and records [implementation gaps](docs/data_catalog.md#specification-and-gaps).

| Check | What to verify |
| --- | --- |
| [A1 · Batch coverage](docs/data_catalog.md#a1-batch-coverage) | Bronze matches the delivered files and Silver retains the expected rows after filtering. |
| [A2 · Measure lineage](docs/data_catalog.md#a2-measure-lineage) | Quantity, price and sales reconcile to independent source fields. |
| [A3 · Key uniqueness](docs/data_catalog.md#a3-key-uniqueness) | ERP lookup keys and Gold business numbers are present and unique. |
| [A4 · Fact coverage](docs/data_catalog.md#a4-fact-coverage) | Dimension joins preserve line counts and resolve customer and product numbers. |
| [A5 · Country mapping](docs/data_catalog.md#a5-country-mapping) | Australian source records retain their country in Silver. |

Additional references include the [exploratory SQL tests](tests/), [Silver transformation scripts](Transformation/Silver_Layer/), [draft naming conventions](docs/specs/naming-conventions.md) and [early CRM glossary](docs/data-dictionary.md).

---

**Johny Payeras** · [MIT License](LICENSE)
