# Retail sales data catalog

**SQL-y26 · SQL Server 2022 · DataWarehouse**

Six CSV extracts feed twelve tables and three views. This catalog describes the local SQL as written. The [acceptance checks](#acceptance-checks) define expected results for a completed batch.

Start with [Gold](#gold-sales-data-mart) to query orders by customer and product. Use the [join guide](#join-guide) to connect the tables, or follow a field back through [Silver](#silver) and [Bronze](#bronze) to its source.

> [!WARNING]
> **Validate sales before reporting.** The Silver loader reads `sls_price` for all three sales measures. Quantity and total sales can be wrong even when the joins succeed. The country mapping also classifies `AUSTRALIA` as `UNITED STATES`. See the [worked example](#sales-calculation) and [acceptance checks](#acceptance-checks).

| Section | What it answers |
| --- | --- |
| [Architecture and lineage](#architecture-and-lineage) | How do files become a sales mart? |
| [Bronze](#bronze) · [CRM](#bronze-crm) · [ERP](#bronze-erp) | Which file supplies each raw field? |
| [Silver](#silver) · [CRM](#silver-crm) · [ERP](#silver-erp) | Which values change, which rows survive and why? |
| [Gold sales data mart](#gold-sales-data-mart) | What does each dimension or fact row represent? |
| [Join guide](#join-guide) · [Sales metrics](#sales-metrics) | Which keys and aggregations can analysts use? |
| [Specification and gaps](#specification-and-gaps) · [Acceptance checks](#acceptance-checks) | Where does implementation differ from intent, and how can we verify it? |

## Architecture and lineage

The warehouse uses **Medallion architecture** to separate raw ingestion, data preparation and reporting. It runs on SQL Server in Docker on macOS. **Kimball dimensional modeling** shapes the Gold layer into a sales star. Customers and products describe each sale. ERP attributes are folded into those dimensions, so reports can use the star without separate location or category joins.

| Stage | Input and processing | Output and refresh |
| --- | --- | --- |
| Extraction | Pull full CRM and ERP file extracts into the SQL Server container. The [constitution](constitution.md) describes a daily 08:00 local copy job. | Six files under `/tmp`. The schedule covers file transfer only. |
| Bronze | [`Bronze.sp_load_bronze_tables`](../Ingestion/Bronze_Ingestion/Script_Store_Procedure_Bronze_Layer.sql) truncates each table and uses `BULK INSERT`. | Six source-shaped tables holding the latest loaded batch. |
| Silver | [`Silver.load_silver_tables`](../Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql) truncates and rebuilds tables from Bronze. | Six source-aligned tables with typed dates, measures and standardized join fields. |
| Gold | Two dimension views integrate CRM and ERP. One fact view resolves each sale against the dimensions. | Three views read Silver at query time for Power BI and ad hoc SQL. There is no physical Gold load. |

Run Bronze before Silver, and query Gold after the full refresh finishes. Neither procedure wraps the entire batch in a transaction. A failed or in-progress refresh can expose empty tables or a mixture of batches. The Bronze definition uses `ALTER PROCEDURE` and assumes the procedure already exists.

### Source to report

Each arrow represents a data dependency. The two dimensions also supply the business numbers exposed by the fact.

```mermaid
flowchart LR
    subgraph B[Bronze]
        BC[crm_cust_info]
        BE[erp_cust]
        BL[erp_loc]
        BP[crm_prd_info]
        BK[erp_px_cat]
        BS[crm_sales_info]
    end
    subgraph S[Silver]
        SC[crm_cust_info]
        SE[erp_cust]
        SL[erp_loc]
        SP[crm_prd_info]
        SK[erp_px_cat]
        SS[crm_sales_info]
    end
    subgraph G[Gold]
        C[dim_customers]
        P[dim_products]
        F[fact_sales]
    end
    CRM[CRM files] --> BC --> SC --> C
    CRM --> BP --> SP --> P
    CRM --> BS --> SS --> F
    ERP[ERP files] --> BE --> SE --> C
    ERP --> BL --> SL --> C
    ERP --> BK --> SK --> P
    C --> F
    P --> F
```

The [architecture diagram](../Diagrams/Arquitecture_Diagram.drawio) describes the intended platform. The [data flow and integration model](../Diagrams/Data_Flow_Diagram.drawio) illustrates the source relationships. This catalog uses the SQL for physical names, transformations and join conditions.

## Bronze

[Bronze DDL](../DDL/DDL_Bronze.sql) · [File loader](../Ingestion/Bronze_Ingestion/Script_Store_Procedure_Bronze_Layer.sql)

**Grain** means what one row represents. Each Bronze row corresponds to one parsed CSV record. The loader skips the header, splits fields on commas and maps them by position. It sets `ROWTERMINATOR = '0x0a'` for CRM customers and products and uses the default row terminator with `TABLOCK` for the other four files.

All 32 Bronze columns use **`VARCHAR(50)`**, including dates, amounts and IDs. The lists below follow file order. The DDL declares no primary keys, foreign keys or unique constraints in Bronze or Silver. Join keys in this catalog describe expected matches.

### Bronze CRM

| Source file | Container file | Table | Row represents |
| --- | --- | --- | --- |
| `source_crm/cust_info.csv` | `/tmp/cust_info.csv` | `Bronze.crm_cust_info` | A customer record, potentially repeated by ID |
| `source_crm/prd_info.csv` | `/tmp/prd_info.csv` | `Bronze.crm_prd_info` | A product record with source validity dates |
| `source_crm/sales_details.csv` | `/tmp/sales_details.csv` | `Bronze.crm_sales_info` | A sales detail record within an order |

#### Bronze.crm_cust_info

| Column | Meaning and downstream use |
| --- | --- |
| `cst_id` | CRM customer ID used to select one record per ID. |
| `cst_key` | Customer business number shared with sales and ERP after standardization. |
| `cst_firstname` | Given name. |
| `cst_lastname` | Family name. |
| `cst_marital_status` | Source marital status code. |
| `cst_gndr` | CRM gender code, preferred in Gold when recognized. |
| `cst_create_date` | Customer creation date text used to rank records. |

#### Bronze.crm_prd_info

| Column | Meaning and downstream use |
| --- | --- |
| `prd_id` | CRM product record ID. |
| `prd_key` | Composite value containing category and product number. |
| `prd_nm` | Product name. |
| `prd_cost` | Product cost text. Currency and cost basis are unspecified. |
| `prd_line` | Product line code. |
| `prd_start_dt` | Source start date used to sequence product versions. |
| `prd_end_dt` | Source end date preserved here. Silver derives a replacement. |

#### Bronze.crm_sales_info

| Column | Meaning and downstream use |
| --- | --- |
| `sls_ord_num` | Order reference. Several lines can share an order. |
| `sls_prd_key` | Product number without the category prefix. |
| `sls_cust_id` | Customer ID text to be prefixed in Silver. |
| `sls_order_dt` | Date the customer placed the order. |
| `sls_ship_dt` | Shipment date. |
| `sls_due_dt` | Due date. The source does not specify the obligation. |
| `sls_sales` | Reported line amount. The current loader ignores this input. |
| `sls_quantity` | Reported line quantity. The current loader ignores this input. |
| `sls_price` | Price text used for all three numeric inputs in the current loader. |

### Bronze ERP

| Source file | Container file | Table | Row represents |
| --- | --- | --- | --- |
| `source_erp/CUST_AZ12.csv` | `/tmp/cust_az12.csv` | `Bronze.erp_cust` | A customer demographic record |
| `source_erp/LOC_A101.csv` | `/tmp/loc_a101.csv` | `Bronze.erp_loc` | A customer location record |
| `source_erp/PX_CAT_G1V2.csv` | `/tmp/px_cat_g1v2.csv` | `Bronze.erp_px_cat` | A product classification record |

#### Bronze.erp_cust

| Column | Meaning and downstream use |
| --- | --- |
| `CID` | Customer identifier expected to include a three-character prefix. |
| `BDATE` | Customer birth date text. |
| `GEN` | ERP gender value used when CRM has no recognized value. |

#### Bronze.erp_loc

| Column | Meaning and downstream use |
| --- | --- |
| `CID` | Customer identifier expected to include a separator at position three. |
| `CNTRY` | Country name or abbreviation. |

#### Bronze.erp_px_cat

| Column | Meaning and downstream use |
| --- | --- |
| `ID` | Category identifier with a separator at position three. |
| `CAT` | Product category label. |
| `SUBCAT` | Product subcategory label. |
| `MAINTENANCE` | Source maintenance indicator for the classification. |

## Silver

[Silver DDL](../DDL/DDL_Silver.sql) · [Silver loader](../Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql)

Each table reads its same-named Bronze table. Unless a rule names a different input, the source column has the same name as the target. `TRY_CONVERT` returns `NULL` for a failed text-to-date or text-to-number conversion. Direct casts and implicit conversions can stop the load.

**Shared audit field** — All six tables add `dwh_create_date DATETIME DEFAULT GETDATE()`. Each insert omits this column, so SQL Server supplies the server time on insert. A full reload replaces the timestamp. It tracks loading time, independent of the source event date.

### Silver CRM

#### Silver.crm_cust_info

**Grain** — One selected row per non-null raw `cst_id`. The loader assigns `ROW_NUMBER()` by ID, sorts raw `cst_create_date` text descending and keeps row 1. Ties lack a second sort key. Ranking precedes date conversion, so malformed text can win. Distinct text IDs may also become the same integer.

| Column | SQL type | Transformation |
| --- | --- | --- |
| `cst_id` | `INT` | Convert the retained text ID on insert. |
| `cst_key` | `VARCHAR(50)` | Keep the source business number unchanged for ERP and sales joins. |
| `cst_firstname` | `VARCHAR(50)` | Trim surrounding spaces. |
| `cst_lastname` | `VARCHAR(50)` | Trim surrounding spaces. |
| `cst_marital_status` | `VARCHAR(50)` | Trim and uppercase. Map `M` to `Married` and `S` to `Single`. Otherwise use `NA`. |
| `cst_gndr` | `VARCHAR(50)` | Trim and uppercase. Map `F` to `Female` and `M` to `Male`. Otherwise use `NA`. |
| `cst_create_date` | `DATE` | Strip carriage returns and line feeds, trim, turn blanks into nulls and try style 23 (`yyyy-mm-dd`). |

#### Silver.crm_prd_info

**Grain** — One row per source product version. The original composite key groups versions. The shorter product number connects to sales.

| Column | SQL type | Transformation |
| --- | --- | --- |
| `prd_id` | `INT` | Convert the source record ID on insert. |
| `cat_id` | `VARCHAR(50)` | Take characters 1–5 of Bronze `prd_key` and replace underscores with hyphens. |
| `prd_key` | `VARCHAR(50)` | Keep Bronze `prd_key` from character 7 onward, skipping the separator at position 6. |
| `prd_nm` | `VARCHAR(50)` | Copy the product name unchanged. |
| `prd_cost` | `INT` | Apply `ISNULL(prd_cost, 0)` before conversion to integer. A missing cost becomes zero. |
| `prd_line` | `VARCHAR(50)` | Trim and uppercase. Map `M` to `Mountain`, `R` to `Road`, `S` to `Other Sales` and `T` to `Touring`. Otherwise use `NA`. |
| `prd_start_dt` | `DATE` | Insert the raw start value into the date column using implicit conversion. |
| `prd_end_dt` | `DATE` | Ignore the raw end date. Strip line breaks, trim and parse starts with style 23. Use `LEAD` on these starts in ascending order within each full Bronze `prd_key`. |

For example, if a product starts on 2024-01-01 and changes on 2024-07-01, the first row ends on **2024-07-01**. Treat that end as exclusive when analyzing versions in Silver. The last row has a null end date. Gold uses that condition alone, so a future-dated last row can qualify as current.

#### Silver.crm_sales_info

**Grain** — One row per accepted source detail. The loader neither groups nor deduplicates order lines. No line ID is defined.

**Row selection** — The trimmed order date must have eight characters. After conversion, the order date must be strictly earlier than both the ship date and the due date. Null or invalid dates fail the comparisons, as do same-day shipments. The loader permits shipping after the due date.

| Column | SQL type | Transformation |
| --- | --- | --- |
| `sls_ord_num` | `VARCHAR(50)` | Trim spaces. Preserve repeated order references. |
| `sls_prd_key` | `VARCHAR(50)` | Trim spaces to match the Silver product number. |
| `sls_cust_id` | `VARCHAR(50)` | Prefix a nonblank trimmed ID with `AW000`. Blank or null becomes `NULL`. An existing prefix would be added again. |
| `sls_order_dt` | `DATE` | Trim, convert blanks to nulls and try style 112 (`yyyymmdd`). |
| `sls_ship_dt` | `DATE` | Apply the same style 112 conversion to the shipping date. |
| `sls_due_dt` | `DATE` | Apply the same style 112 conversion to the due date. |
| `sls_sales` | `DECIMAL(12,2)` | Use the amount rule below. The current candidate amount comes from Bronze `sls_price`. |
| `sls_quantity` | `INT` | Parse Bronze `sls_price` as a decimal, then convert to integer on insert, truncating any fractional part. |
| `sls_price` | `DECIMAL(12,2)` | Strip line breaks, trim, convert blanks to nulls and try decimal conversion of Bronze `sls_price`. |

##### Sales calculation

The [numeric expressions](../Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql#L115-L122) all parse the same price field. The [amount rule](../Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql#L149-L161) runs on the decimal candidates before quantity is stored as an integer.

1. If price and quantity are present and the candidate amount is missing, nonpositive or different from their product, use price × quantity.
2. Otherwise keep a positive candidate amount.
3. Otherwise return `NULL`.

| Illustrative accepted line | Price | Quantity | Amount |
| --- | ---: | ---: | ---: |
| Source values | 10.00 | 2 | 20.00 |
| Parsed candidates in the current procedure | 10.00 | 10.00 | 10.00 |
| Stored in Silver and exposed in Gold | 10.00 | 10 | 100.00 |

This line would pass a check of `total_sales = price * quantity` inside Gold. [Check A2](#a2-measure-lineage) compares independent Bronze inputs so the same mistake cannot validate itself.

### Silver ERP

Each ERP load projects a row per source record. No ERP table deduplicates its join key. Multiple matches can duplicate dimension rows and inflate sales totals.

#### Silver.erp_cust

| Column | SQL type | Transformation |
| --- | --- | --- |
| `CID` | `VARCHAR(50)` | Drop the first three characters regardless of their value. The SQL uses `REPLACE` on the prefix alone to return the substring starting at position 4. |
| `BDATE` | `DATE` | Cast the text to date. Return `NULL` when the date is greater than or equal to `GETDATE()`. Today's midnight usually precedes the current time, so today's date can pass. Malformed text can fail the cast. |
| `GEN` | `VARCHAR(50)` | Search trimmed uppercase text for `F` first, then `M`. Return `FEMALE`, `MALE` or `NA`. |

#### Silver.erp_loc

| Column | SQL type | Transformation |
| --- | --- | --- |
| `CID` | `VARCHAR(50)` | Concatenate characters 1–2 and up to ten characters starting at position 4. This skips position 3 unconditionally. |
| `CNTRY` | `VARCHAR(50)` | Search uppercase trimmed text using the ordered substring rules below. The first match wins. |

| Search order | Matched text | Stored country |
| --- | --- | --- |
| 1–2 | `US`, then `USA ` with a trailing space | `UNITED STATES` |
| 3 | `FRANCE` | `FRANCE` |
| 4 | `DE` | `GERMANY` |
| 5–9 | `AUSTRALIA`, `CANADA`, `UNITED KINGDOM`, `GERMANY`, `UNITED STATES` | Corresponding uppercase name if reached |
| Fallback | Unmatched or missing | `NA` |

The [first pattern](../Ingestion/Silver_Ingestion/Store_Procedure_Silver_Ingestion.sql#L214-L225) matches the letters **US** in **AUSTRALIA**. The later Australia branch cannot handle that value.

#### Silver.erp_px_cat

| Column | SQL type | Transformation |
| --- | --- | --- |
| `ID` | `VARCHAR(50)` | Combine the first two trimmed characters, a hyphen replacing the third character, and the trimmed ID from position 4. The separator expression reads position 3 before trimming the full ID, so leading spaces can affect the result. |
| `CAT` | `VARCHAR(50)` | Trim the category label. |
| `SUBCAT` | `VARCHAR(50)` | Trim the subcategory label. |
| `MAINTENANCE` | `VARCHAR(50)` | Search uppercase trimmed text for `NO` or `N` first, then `YES` or `Y`. Return `NO` or `YES` respectively. Otherwise retain the uppercase trimmed input. |

## Gold sales data mart

The mart answers questions about **what sold, to whom and when**. It exposes one transaction fact and two current-state dimensions. Order number is a **degenerate dimension**, an order identifier carried directly on the fact. Order, ship and due dates are separate fields. There is no calendar dimension in this model.

```mermaid
erDiagram
    dim_customers o|--o{ fact_sales : customer_number
    dim_products o|--o{ fact_sales : product_number
    dim_customers {
        bigint customer_key
        int customer_id
        string customer_number
        string country
    }
    fact_sales {
        string order_number
        string customer_number
        string product_number
        date order_date
        date ship_date
        date due_date
        decimal total_sales
        int quantity
        decimal price
    }
    dim_products {
        bigint product_key
        int product_id
        string product_number
        string product_name
        string category
    }
```

The diagram shows selected attributes and expected cardinalities. A sales line may have zero or one match in each dimension. A dimension member can appear on many lines. Run [A3](#a3-key-uniqueness) to detect violations.

**History** — Gold presents a Type 1 current-state view. Older orders receive current customer and product attributes when queried. Silver keeps the product versions in the current extract, but the fact never matches products by order date. These views do not preserve historical snapshots.

**Keys** — `ROW_NUMBER()` generates both dimension keys at query time. Their values can shift after reloads or when ordering values tie. The fact exposes business numbers for both relationships. Use those numbers in SQL and Power BI. Do not persist the generated row numbers as stable warehouse identifiers.

### Gold.dim_customers

[View definition](../Ingestion/Gold_Ingestion/dim_customers.sql) · **CRM + ERP** · One row per retained CRM customer if each ERP lookup matches at most once.

In this view, `c` is `Silver.crm_cust_info`, `e` is `Silver.erp_cust` and `l` is `Silver.erp_loc`. SQL types below follow the projected expressions and source DDL.

| Column | SQL type | Origin and meaning |
| --- | --- | --- |
| `customer_key` | `BIGINT` | `ROW_NUMBER()` ordered by `c.cst_id`. |
| `customer_id` | `INT` | `c.cst_id`, the numeric CRM identifier. |
| `customer_number` | `VARCHAR(50)` | `c.cst_key`, the business number used by the fact. |
| `fisrt_name` | `VARCHAR(50)` | `c.cst_firstname`, the given name. The view spells the alias `fisrt_name`. |
| `last_name` | `VARCHAR(50)` | `c.cst_lastname`, the family name. |
| `marital_status` | `VARCHAR(50)` | `c.cst_marital_status`, the decoded CRM status. |
| `gender` | `VARCHAR(50)` | Prefer `c.cst_gndr` when different from `NA`. Otherwise use `COALESCE(e.GEN, 'NA')`. CRM values use title case and ERP values use uppercase. |
| `country` | `VARCHAR(50)` | `l.CNTRY`. A missing lookup yields `NULL`, while a matched but unrecognized country yields `NA`. |
| `birthdate` | `DATE` | `e.BDATE`, the ERP birth date after validation. |
| `create_date` | `DATE` | `c.cst_create_date`, the CRM creation date. |

### Gold.dim_products

[View definition](../Ingestion/Gold_Ingestion/dim_products.sql) · **CRM + ERP** · One row per open-ended CRM version before category enrichment. The intended reporting grain is one row per product number.

Here `p` is `Silver.crm_prd_info` filtered to `prd_end_dt IS NULL` and `k` is `Silver.erp_px_cat`. Two original composite keys can share a shortened product number. Verify uniqueness after filtering and enrichment.

| Column | SQL type | Origin and meaning |
| --- | --- | --- |
| `product_key` | `BIGINT` | `ROW_NUMBER()` ordered by `p.prd_start_dt`, then `p.prd_key`. |
| `product_id` | `INT` | `p.prd_id`, the CRM product record ID. |
| `product_number` | `VARCHAR(50)` | `p.prd_key`, the shortened number used by the fact. |
| `product_name` | `VARCHAR(50)` | `p.prd_nm`, the product label. |
| `product_line` | `VARCHAR(50)` | `p.prd_line`, the decoded product line. |
| `category_id` | `VARCHAR(50)` | `p.cat_id`, retained even if ERP has no match. |
| `category` | `VARCHAR(50)` | `k.CAT`, the ERP category. |
| `subcategory` | `VARCHAR(50)` | `k.SUBCAT`, the ERP subcategory. |
| `maintenance` | `VARCHAR(50)` | `k.MAINTENANCE`, the classification's maintenance flag. |
| `product_cost` | `INT` | `p.prd_cost`, current cost with missing values defaulted to zero. Historical margins require additional cost evidence. |
| `prodcut_start_date` | `DATE` | `p.prd_start_dt`, the selected version's start. The view spells the alias `prodcut_start_date`. |

### Gold.fact_sales

[View definition](../Ingestion/Gold_Ingestion/fact_sales.sql) · **CRM sales + integrated dimensions** · One row per accepted Silver detail **if** each dimension returns at most one match. No aggregation or line identifier is added. Neither order number alone nor an order and product pair is guaranteed unique.

Here `s` is `Silver.crm_sales_info`, `p` is `Gold.dim_products` and `c` is `Gold.dim_customers`.

| Column | SQL type | Origin and meaning |
| --- | --- | --- |
| `order_number` | `VARCHAR(50)` | `s.sls_ord_num`, the reference shared by lines of an order. |
| `product_number` | `VARCHAR(50)` | `p.product_number`, resolved from `s.sls_prd_key`. Null on a missed lookup. |
| `customer_number` | `VARCHAR(50)` | `c.customer_number`, resolved from `s.sls_cust_id`. Null on a missed lookup. |
| `order_date` | `DATE` | `s.sls_order_dt`, the date used for order-period reporting. |
| `ship_date` | `DATE` | `s.sls_ship_dt`, the date used for shipment reporting. |
| `due_date` | `DATE` | `s.sls_due_dt`, the source due date. |
| `total_sales` | `DECIMAL(12,2)` | `s.sls_sales`, the Silver line amount affected by the price mapping. |
| `quantity` | `INT` | `s.sls_quantity`, currently derived from price. |
| `price` | `DECIMAL(12,2)` | `s.sls_price`, the parsed source price. |

## Join guide

Every implemented relationship below uses `LEFT JOIN`. The driving row survives a missing lookup. If a lookup matches twice, the driving row appears twice. Multiple nonunique joins can multiply the same sale several times.

| Build or query | Left field | Right field | Expected matches per left row |
| --- | --- | --- | --- |
| Customer demographics | `Silver.crm_cust_info.cst_key` | `Silver.erp_cust.CID` | 0 or 1 |
| Customer location | `Silver.crm_cust_info.cst_key` | `Silver.erp_loc.CID` | 0 or 1 |
| Product classification | `Silver.crm_prd_info.cat_id` | `Silver.erp_px_cat.ID` | 0 or 1 for each open version |
| Resolve sale to customer | `Silver.crm_sales_info.sls_cust_id` | `Gold.dim_customers.customer_number` | 1 desired, 0 retained |
| Resolve sale to product | `Silver.crm_sales_info.sls_prd_key` | `Gold.dim_products.product_number` | 1 desired, 0 retained |
| Analyze sales by customer | `Gold.fact_sales.customer_number` | `Gold.dim_customers.customer_number` | 0 or 1 |
| Analyze sales by product | `Gold.fact_sales.product_number` | `Gold.dim_products.product_number` | 0 or 1 |

### Trace a customer and product

These illustrative values show why raw Bronze fields need preparation before joining.

| Source input | Silver result | Destination |
| --- | --- | --- |
| CRM customer `cst_key = AW00011000` | `AW00011000` unchanged | `dim_customers.customer_number` |
| CRM sale `sls_cust_id = 11000` | `AW00011000` after prefixing | Matches the customer number |
| ERP customer `CID = NASAW00011000` | `AW00011000` after dropping three characters | Supplies birth date and fallback gender |
| ERP location `CID = AW-00011000` | `AW00011000` after skipping character 3 | Supplies country |
| CRM product `prd_key = CO-RF-FR-R92B-58` | `cat_id = CO-RF` and `prd_key = FR-R92B-58` | Supplies category ID and product number |
| ERP category `ID = CO_RF` | `CO-RF` after changing the separator | Matches the product's category ID |
| CRM sale `sls_prd_key = FR-R92B-58` | `FR-R92B-58` after trimming | Matches `dim_products.product_number` |

### Inspect the source joins

Run all examples in the `DataWarehouse` database. These read-only queries show how the two views select attributes without exposing customer names or dates of birth.

```sql
SELECT TOP (20) c.cst_key, l.CNTRY,
       CASE WHEN c.cst_gndr <> 'NA' THEN c.cst_gndr
            ELSE COALESCE(e.GEN, 'NA') END AS gender
FROM Silver.crm_cust_info AS c
LEFT JOIN Silver.erp_loc AS l ON l.CID = c.cst_key
LEFT JOIN Silver.erp_cust AS e ON e.CID = c.cst_key
ORDER BY c.cst_key;

SELECT TOP (20) p.prd_key, p.cat_id, k.CAT, k.SUBCAT
FROM Silver.crm_prd_info AS p
LEFT JOIN Silver.erp_px_cat AS k ON k.ID = p.cat_id
WHERE p.prd_end_dt IS NULL
ORDER BY p.prd_key;
```

### Query the star

Use the fact as the driving view. The dimension lookups inside the fact already replace unmatched business numbers with nulls. To recover the original failed keys, start from Silver as in [A4](#a4-fact-coverage).

```sql
SELECT TOP (50) f.order_number, f.order_date, f.customer_number,
       c.country, f.product_number, p.product_name, p.category,
       f.quantity, f.price, f.total_sales
FROM Gold.fact_sales AS f
LEFT JOIN Gold.dim_customers AS c ON c.customer_number = f.customer_number
LEFT JOIN Gold.dim_products AS p ON p.product_number = f.product_number
ORDER BY f.order_date DESC, f.order_number, f.product_number;
```

## Sales metrics

These are proposed reporting definitions over the existing views. Run [A1–A5](#acceptance-checks) before publishing results. Confirm currency, price basis, returns and discounts with the source owner. The model has no currency column or explicit refund policy.

| Metric | Calculation | Interpretation |
| --- | --- | --- |
| Sales lines | `COUNT_BIG(*)` | Accepted lines after dimension lookups. Compare with Silver for duplication. |
| Orders | `COUNT(DISTINCT order_number)` | Distinct non-null order references. Verify they are unique across the reporting scope. |
| Units | `SUM(CAST(quantity AS BIGINT))` | Additive line quantity. Blocked by the Silver mapping issue. |
| Sales amount | `SUM(total_sales)` | Sum the stored line amounts once. Blocked by the Silver mapping issue. |
| Average order value | Sales amount divided by distinct orders | Compute at the desired order scope. A category filter includes only the selected lines. |
| Realized amount per unit | Sales amount divided by units | Quantity-weighted ratio. Adding line prices has no useful unit interpretation. |
| Customers with sales | `COUNT(DISTINCT customer_number)` | Counts matched customer numbers only. |

### Monthly orders and sales

This example groups by order month. It excludes missing and blank order numbers so the sales numerator and order denominator cover the same orders. A zero denominator yields `NULL`. Aggregates ignore null measures, so investigate missing values before publishing.

```sql
;WITH monthly AS (
    SELECT DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1) AS order_month,
           COUNT(DISTINCT order_number) AS orders,
           SUM(CAST(quantity AS BIGINT)) AS units,
           SUM(total_sales) AS sales_amount
    FROM Gold.fact_sales
    WHERE NULLIF(TRIM(order_number), '') IS NOT NULL
    GROUP BY DATEFROMPARTS(YEAR(order_date), MONTH(order_date), 1)
)
SELECT order_month, orders, units, sales_amount,
       CAST(sales_amount / NULLIF(orders, 0) AS DECIMAL(19,2)) AS avg_order_value,
       CAST(sales_amount / NULLIF(units, 0) AS DECIMAL(19,2)) AS amount_per_unit
FROM monthly
ORDER BY order_month;
```

## Specification and gaps

This catalog applies **Spec-Driven Development (SDD)** by connecting the [active constitution](constitution.md) and [draft naming conventions](specs/naming-conventions.md) to executable SQL and observable results. The DDL defines physical types. The two stored procedures define the load path. Gold view definitions define the reporting interface. Exploratory scripts illustrate development work.

| ID | Requirement or design intent | Evidence in the local SQL | Verification |
| --- | --- | --- | --- |
| S1 | Preserve source-shaped data and refresh in full batches. | Both procedures truncate and reload. Sales and products come from CRM. The constitution's example assigns sales and inventory to ERP. No inventory feed appears in these six loads. | Compare the [Bronze inventory](#bronze) with the delivered extracts and run A1. |
| S2 | Clean records without changing the meaning of sales measures. | The Silver procedure parses price three times. The [sales test](../tests/Test_Silver_crm_sales_info.sql) reads independent inputs and uses absolute values, unlike the procedure. | A2 tests independent inputs while retaining the procedure's signed arithmetic. Confirm how returns should work before changing it. |
| S3 | Expose one current customer and product per business number. | Customers are ranked by raw ID and products filtered by open end date. Lookups and shortened keys can cause duplicates. | A3 checks both ERP lookups and final dimension numbers. |
| S4 | Preserve accepted lines in a Kimball sales star. | The fact joins by business number. Dimension row numbers are calculated on demand. No physical constraints enforce the model. | A4 checks fact cardinality and identifies missing dimension matches. |
| S5 | Standardize location without changing the country. | Ordered substring matching can misclassify Australia. | A5 checks the affected source population. |
| S6 | Use predictable names and distinguish IDs from generated keys. | `cst_key` and `prd_key` are source business fields. The Gold aliases `fisrt_name` and `prodcut_start_date` contain spelling errors. The [draft glossary](data-dictionary.md) also lists older Bronze types. | Compare the view definitions and DDL with this catalog before changing consumer queries. |

### Open decisions

- Confirm whether same-day shipping should exclude a sale, and what `sls_due_dt` means.
- Confirm how to choose between tied customer records and product versions with equal start dates.
- Agree on the treatment of unknown dimension members, source currencies, negative quantities and prices. Decide whether reports need historical attributes as of the order date.

## Acceptance checks

Run these read-only SQL Server queries against the same completed `DataWarehouse` batch. A zero-row exception report is meaningful only after confirming the underlying tables contain the expected records. Existing [test scripts](../tests/) provide additional exploratory checks.

### A1 Batch coverage

Compare Bronze counts with parsed data rows in each source file, excluding the header. Products and ERP should retain their row counts. Customers should match the count of distinct non-null raw IDs. Sales should match the count eligible under the date rules. Investigate any difference or unexpected empty extract.

```sql
;WITH dates AS (
    SELECT TRY_CONVERT(date, NULLIF(TRIM(sls_order_dt), ''), 112) AS ordered,
           TRY_CONVERT(date, NULLIF(TRIM(sls_ship_dt), ''), 112) AS shipped,
           TRY_CONVERT(date, NULLIF(TRIM(sls_due_dt), ''), 112) AS due
    FROM Bronze.crm_sales_info
    WHERE LEN(TRIM(sls_order_dt)) = 8
)
SELECT 'crm_cust_info' AS dataset, COUNT_BIG(*) AS bronze_rows,
       COUNT_BIG(DISTINCT cst_id) AS expected_silver,
       (SELECT COUNT_BIG(*) FROM Silver.crm_cust_info) AS actual_silver
FROM Bronze.crm_cust_info
UNION ALL
SELECT 'crm_prd_info', COUNT_BIG(*), COUNT_BIG(*),
       (SELECT COUNT_BIG(*) FROM Silver.crm_prd_info) FROM Bronze.crm_prd_info
UNION ALL
SELECT 'crm_sales_info', COUNT_BIG(*),
       (SELECT COUNT_BIG(*) FROM dates WHERE ordered < shipped AND ordered < due),
       (SELECT COUNT_BIG(*) FROM Silver.crm_sales_info) FROM Bronze.crm_sales_info
UNION ALL
SELECT 'erp_cust', COUNT_BIG(*), COUNT_BIG(*),
       (SELECT COUNT_BIG(*) FROM Silver.erp_cust) FROM Bronze.erp_cust
UNION ALL
SELECT 'erp_loc', COUNT_BIG(*), COUNT_BIG(*),
       (SELECT COUNT_BIG(*) FROM Silver.erp_loc) FROM Bronze.erp_loc
UNION ALL
SELECT 'erp_px_cat', COUNT_BIG(*), COUNT_BIG(*),
       (SELECT COUNT_BIG(*) FROM Silver.erp_px_cat) FROM Bronze.erp_px_cat;
```

### A2 Measure lineage

**Proposed pass condition** — Zero differing groups. Rebuild the eligible sales lines using each measure's own Bronze field. Compare expected and actual counts for each combination of order, product, customer and measures. Counting occurrences preserves duplicates without assuming a unique order line key. A positive balance indicates missing expected values and a negative balance indicates extra actual values.

```sql
;WITH parsed AS (
    SELECT TRIM(sls_ord_num) AS ord, TRIM(sls_prd_key) AS prod,
           CASE WHEN NULLIF(TRIM(sls_cust_id), '') IS NOT NULL
                THEN CONCAT('AW000', TRIM(sls_cust_id)) END AS cust,
           TRY_CONVERT(date, NULLIF(TRIM(sls_order_dt), ''), 112) AS ordered,
           TRY_CONVERT(date, NULLIF(TRIM(sls_ship_dt), ''), 112) AS shipped,
           TRY_CONVERT(date, NULLIF(TRIM(sls_due_dt), ''), 112) AS due,
           TRY_CONVERT(int, NULLIF(TRIM(REPLACE(REPLACE(
               sls_quantity, CHAR(13), ''), CHAR(10), '')), '')) AS qty,
           TRY_CONVERT(decimal(12,2), NULLIF(TRIM(REPLACE(REPLACE(
               sls_price, CHAR(13), ''), CHAR(10), '')), '')) AS price,
           TRY_CONVERT(decimal(12,2), NULLIF(TRIM(REPLACE(REPLACE(
               sls_sales, CHAR(13), ''), CHAR(10), '')), '')) AS amount
    FROM Bronze.crm_sales_info
    WHERE LEN(TRIM(sls_order_dt)) = 8
), comparison AS (
    SELECT ord, prod, cust, qty, price,
           CASE WHEN price IS NOT NULL AND qty IS NOT NULL
                     AND (amount IS NULL OR amount <= 0 OR amount <> price * qty)
                THEN price * qty
                WHEN amount > 0 THEN amount END AS sales,
           CAST(1 AS bigint) AS balance
    FROM parsed
    WHERE ordered < shipped AND ordered < due
    UNION ALL
    SELECT sls_ord_num, sls_prd_key, sls_cust_id, sls_quantity,
           sls_price, sls_sales, -1
    FROM Silver.crm_sales_info
)
SELECT ord, prod, cust, qty, price, sales, SUM(balance) AS expected_minus_actual
FROM comparison
GROUP BY ord, prod, cust, qty, price, sales
HAVING SUM(balance) <> 0;
```

### A3 Key uniqueness

**Proposed pass condition** — Zero rows. Each lookup key should be populated and unique on the lookup side. A duplicate ERP key can multiply customers or products before the fact is built.

```sql
;WITH lookups AS (
    SELECT 'erp_cust' AS dataset, CID AS business_number FROM Silver.erp_cust
    UNION ALL SELECT 'erp_loc', CID FROM Silver.erp_loc
    UNION ALL SELECT 'erp_px_cat', ID FROM Silver.erp_px_cat
    UNION ALL SELECT 'dim_customers', customer_number FROM Gold.dim_customers
    UNION ALL SELECT 'dim_products', product_number FROM Gold.dim_products
)
SELECT dataset, business_number, COUNT_BIG(*) AS occurrences
FROM lookups
GROUP BY dataset, business_number
HAVING NULLIF(TRIM(business_number), '') IS NULL OR COUNT_BIG(*) > 1;
```

### A4 Fact coverage

**Proposed pass condition** — The two counts agree and the second result returns no rows. A higher fact count indicates duplicate lookup matches. Equal counts alone cannot detect missed lookups because the joins preserve unmatched sales lines.

```sql
SELECT (SELECT COUNT_BIG(*) FROM Silver.crm_sales_info) AS accepted_lines,
       (SELECT COUNT_BIG(*) FROM Gold.fact_sales) AS fact_lines;

SELECT s.sls_ord_num, s.sls_cust_id, s.sls_prd_key,
       CASE WHEN c.customer_number IS NULL THEN 1 ELSE 0 END AS missing_customer,
       CASE WHEN p.product_number IS NULL THEN 1 ELSE 0 END AS missing_product
FROM Silver.crm_sales_info AS s
LEFT JOIN Gold.dim_customers AS c ON c.customer_number = s.sls_cust_id
LEFT JOIN Gold.dim_products AS p ON p.product_number = s.sls_prd_key
WHERE c.customer_number IS NULL OR p.product_number IS NULL;
```

### A5 Country mapping

**Proposed pass condition** — Zero rows for a batch containing Australian customers. Investigate missing locations as well as incorrectly assigned countries. Check A3 first to rule out duplicate location IDs.

```sql
SELECT b.CNTRY AS source_country, l.CNTRY AS silver_country,
       COUNT_BIG(*) AS affected_rows
FROM Bronze.erp_loc AS b
LEFT JOIN Silver.erp_loc AS l
    ON l.CID = CONCAT(SUBSTRING(b.CID, 1, 2), SUBSTRING(b.CID, 4, 10))
WHERE UPPER(TRIM(REPLACE(REPLACE(b.CNTRY, CHAR(13), ''), CHAR(10), ''))) = 'AUSTRALIA'
  AND (l.CNTRY IS NULL OR l.CNTRY <> 'AUSTRALIA')
GROUP BY b.CNTRY, l.CNTRY;
```

[Back to overview](#retail-sales-data-catalog)
