# Grocery Orders Analytics Pipeline

Load two synthetic grocery extracts into Snowflake, merge their latest records into analytics tables, then replay the second batch. The expected result is **4 order lines and $19.50 in delivered sales**, including an older order that becomes eligible for revenue when its status changes.

```text
data/*.csv → RAW.GROCERY_STAGE → COPY INTO four RAW tables
                                      ↓ ROW_NUMBER + QUALIFY → MERGE
                   DIM_CUSTOMERS   ORDERS_CURRENT   FACT_ORDER_ITEMS   DIM_PRODUCTS
                                         └───────────────┘
                                           DELIVERED_LINES
                                            ↓            ↓
                                       DAILY_SALES   TOP_PRODUCTS
                   ORDERS_CURRENT → ORDER_COUNTS_BY_STATUS
```

## Run locally on Windows

Open this folder in VS Code. In its PowerShell terminal, run the following with Python 3.8+ (use `py -3` in place of `python` if needed).

```powershell
python scripts/generate_data.py
python scripts/verify_data.py
```

The generator writes six UTF-8 CSVs to `data\` using fixed dates, IDs and prices. Regenerating them reproduces the same bytes. The verifier reads the CSVs, checks counts and references, computes revenue using decimal arithmetic, and applies Batch 2 twice. All data is synthetic. Snowflake authentication happens in your browser.

## Snowsight walkthrough

**Role and compute.** Use a project owner role granted `CREATE DATABASE` and `CREATE WAREHOUSE` on the account, or ask an administrator to provision the named resources. The creator owns the objects. For delegated setup on existing resources, the role needs warehouse and database usage, database `CREATE SCHEMA`, schema usage, `CREATE TABLE` in both schemas, `CREATE FILE FORMAT` and `CREATE STAGE` in RAW, and `CREATE VIEW` in ANALYTICS. Use the view owner role for subsequent view replacements. Upload requires database and RAW schema usage plus stage WRITE (grant READ before WRITE). For a separate execution role, grant usage on compute, database, both schemas and file format, stage READ, raw table INSERT and SELECT, and analytics table SELECT, INSERT and UPDATE plus SELECT on reporting views. [Snowflake privilege reference](https://docs.snowflake.com/en/user-guide/security-access-control-privileges)

1. In **Projects → Workspaces → My Workspace → + Add New → SQL File**, paste [01_setup.sql](sql/01_setup.sql). Select the project owner role in the editor. Run every statement in order (select the whole script and press **Ctrl+Enter**). It creates `GROCERY_ORDERS_DB` and `GROCERY_ORDERS_WH`, an initially suspended X-Small warehouse with 60-second auto-suspend and auto-resume. Use unused project names for the first walkthrough. Setup uses `IF NOT EXISTS` and preserves existing objects, data and warehouse settings. Use the same role and project warehouse for subsequent SQL files. [Snowsight Workspaces](https://docs.snowflake.com/en/user-guide/ui-snowsight/workspaces)
2. Switch the Snowsight user-menu role to the project owner or upload role. Open **Ingestion → Add Data → Load files into a Stage**. Choose all six CSVs listed below. Select database **GROCERY_ORDERS_DB**, schema **RAW**, stage **GROCERY_STAGE**, leave the path empty and select **Upload**. Each file belongs at the stage root. Run `LIST @GROCERY_ORDERS_DB.RAW.GROCERY_STAGE;` and confirm the six case-sensitive filenames before loading. [Snowflake stage upload guide](https://docs.snowflake.com/en/user-guide/data-load-local-file-system-stage-ui)

   | Local file under `data\` | Destination under `@GROCERY_ORDERS_DB.RAW.GROCERY_STAGE/` | Raw table | Rows |
   |---|---|---|---:|
   | b1_customers.csv | b1_customers.csv | CUSTOMERS | 2 |
   | b1_products.csv | b1_products.csv | PRODUCTS | 2 |
   | b1_orders.csv | b1_orders.csv | ORDERS | 2 |
   | b1_order_items.csv | b1_order_items.csv | ORDER_ITEMS | 3 |
   | b2_orders.csv | b2_orders.csv | ORDERS | 2 |
   | b2_order_items.csv | b2_order_items.csv | ORDER_ITEMS | 2 |

3. **Batch 1.** Run [02_load_b1.sql](sql/02_load_b1.sql), [03_merge.sql](sql/03_merge.sql), [04_views.sql](sql/04_views.sql), then [05_verify.sql](sql/05_verify.sql). Use a SQL file per script and execute all its statements. Every row of `B1_RESULT` should read PASS. The other column compares against the future Batch 2 checkpoint.
4. **Batch 2.** Run [06_load_b2.sql](sql/06_load_b2.sql), then **03 → 05**. Every row of `B2_RESULT` should read PASS. The views read the current tables automatically.
5. **Replay COPY separately.** Run **06 → 05** again without changing the staged files. Inspect both COPY results for zero newly loaded files. In 05, raw orders should still total 4 and raw items 5. Snowflake remembers successful loads per target table. This immediate replay uses that history with the default `FORCE = FALSE`. Bulk-load metadata has a 64-day retention window. [Snowflake load metadata](https://docs.snowflake.com/en/user-guide/data-load-considerations-load)
6. **Replay the transformation separately.** Run **03 → 05** once more. Inspect the MERGEs for zero inserts and updates. Confirm all `B2_RESULT` checks still pass. This exercises the same raw rows again, including two copies of L004 already present in RAW.

Starting with a completed database will show the latest checkpoint. Running 02 again preserves later batches. If a COPY fails, inspect its error, correct the input, and retry the load script before merging. If a MERGE errors inside the transaction, issue `ROLLBACK` in the same session before correcting the error and rerunning 03.

## Troubleshoot an empty Batch 1 merge

With Batch 1 already in RAW, start at the source query below. In **Projects → Workspaces**, open a fresh SQL file, select the project role and `GROCERY_ORDERS_WH`, and use this one editor session through COMMIT. Highlight one complete statement at a time and press **Ctrl+Enter**. Wait for each result. [Snowsight editor and results](https://docs.snowflake.com/en/user-guide/ui-snowsight/workspaces)

1. Run the first MERGE's source by itself. Expect **two rows**, C001 / Mira and C002 / Dev, both at revision 1. Stop here if the keys or count differ.

   ```sql
   select trim(customer_id) as customer_id,
          trim(customer_name) as customer_name,
          source_ts,
          revision
   from grocery_orders_db.raw.customers
   qualify row_number() over (
       partition by trim(customer_id) order by source_ts desc, revision desc
   ) = 1;
   ```

2. Paste the current [03_merge.sql](sql/03_merge.sql) into that editor. Run `BEGIN TRANSACTION;` alone. For each of the four MERGEs in file order, select from `merge into` through the semicolon after `insert all by name` and execute. In **Results**, read **number of rows inserted** and **number of rows updated** before continuing. From empty targets the expected insert counts are **2** for DIM_CUSTOMERS, **2** for DIM_PRODUCTS, **2** for ORDERS_CURRENT and **3** for FACT_ORDER_ITEMS. All update counts should be zero.
3. If a MERGE fails, stop at that statement. Copy its full error and SQL text. Open **Query History → Current File** in the bottom toolbar and record the failed statement's query ID. Return to the same editor, select and run `ROLLBACK;` by itself to undo earlier MERGEs in this transaction. For unexpected affected-row counts, record the result and roll back as well. After resolving the discrepancy, restart at `BEGIN TRANSACTION;`. [Query History](https://docs.snowflake.com/en/user-guide/ui-snowsight-activity)
4. When all four results match, select and execute `COMMIT;` alone and confirm success. Run this diagnostic. Its six columns should read **2, 2, 2, 3, 1, 9.25**.

   ```sql
   select
       (select count(*) from grocery_orders_db.analytics.dim_customers) as customers,
       (select count(*) from grocery_orders_db.analytics.dim_products) as products,
       (select count(*) from grocery_orders_db.analytics.orders_current) as orders,
       (select count(*) from grocery_orders_db.analytics.fact_order_items) as order_items,
       (select sum(order_count) from grocery_orders_db.analytics.order_counts_by_status
        where status = 'DELIVERED') as delivered_orders,
       (select sum(revenue) from grocery_orders_db.analytics.daily_sales) as delivered_sales;
   ```

5. Run [05_verify.sql](sql/05_verify.sql) and check all 15 rows of `B1_RESULT`. Each should say PASS. Before loading Batch 2, repeat step 2 from BEGIN, expecting **zero inserted and zero updated for every MERGE** this time. Commit, repeat the diagnostic and rerun 05. The six values and all 15 Batch 1 checks should match the first committed run.

## Model and expected results

A raw row represents one received record. Each MERGE scans the small raw history, trims text, and selects one winner per normalized key using `ROW_NUMBER` and `QUALIFY`. New keys insert. An existing key updates only for a greater `(source_ts, revision)` pair. The source contract requires identical payloads for equal versions of the same key. Batch 2 exercises both cases: O002 advances its revision within the same timestamp, and the two L004 rows are identical retransmissions. All four MERGEs commit together.

The fact grain is one stable source line ID. It carries the price charged as `NUMBER(12,2)`. Each order header has one current status, customer and order date. Daily sales group delivered lines by the **original order date**. Only DELIVERED orders contribute `quantity × unit_price` in synthetic USD, excluding fees and taxes. Status counts include every current order, counted once regardless of line count.

| Checkpoint | Customers / products | Current orders | Fact lines | Pending / delivered | Jan 10 sales | Jan 11 sales | Total |
|---|---:|---:|---:|---:|---:|---:|---:|
| Batch 1 | 2 / 2 | 2 | 3 | 1 / 1 | $9.25 | — | $9.25 |
| After Batch 2 | 2 / 2 | 3 | 4 | 0 / 3 | $12.75 | $6.75 | $19.50 |
| After replay | 2 / 2 | 3 | 4 | 0 / 3 | $12.75 | $6.75 | $19.50 |

O002 contributes $3.50 when its pending order becomes delivered. Its original line L003 stays unchanged. New order O003 adds three units of milk at $2.25 each. Together the changes add $10.25. To inspect product rankings after Batch 2, run the following query. Rice ranks first at $10.50, followed by milk at $9.00.

```sql
select * from grocery_orders_db.analytics.top_products order by revenue_rank, product_id;
```

**Verification status.** Local generation, byte-for-byte regeneration and Python fixture checks passed. Live Snowflake setup, COPY history, MERGE execution and reporting checks are pending. Steps 3–6 give the expected results for a fresh project database.

## Three interview talking points

1. **Grain controls counting.** Counting current order headers gives two orders in Batch 1. Counting their fact rows gives three lines. Each metric starts from the table with the matching grain.
2. **Replay has two layers.** COPY history protects the landing tables during file replay. Version selection and a guarded MERGE protect facts when the raw input itself contains duplicates or the transformation runs twice.
3. **Status changes can revise an earlier sales day.** Joining current order status at query time lets O002 enter Jan 10 sales without receiving or rewriting L003. Historical as-of reporting would require preserving status history in the reporting model.

## Optional follow-up

After reproducing both checkpoints, explore Streams on the raw tables to identify changed keys and a Task to schedule the merge. Keep the same version ordering for late arrivals and rerun the revenue and replay checks before adopting the incremental implementation.
