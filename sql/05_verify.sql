use warehouse grocery_orders_wh;
use database grocery_orders_db;
use schema analytics;

-- Read the column for your checkpoint. After replay use b2_result again.
with checks(metric, actual, expected_b1, expected_b2) as (
    select 'raw_customers', (select count(*) from grocery_orders_db.raw.customers), 2, 2
    union all
    select 'raw_products', (select count(*) from grocery_orders_db.raw.products), 2, 2
    union all
    select 'raw_orders', (select count(*) from grocery_orders_db.raw.orders), 2, 4
    union all
    select 'raw_order_items', (select count(*) from grocery_orders_db.raw.order_items), 3, 5
    union all
    select 'dim_customers', (select count(*) from grocery_orders_db.analytics.dim_customers), 2, 2
    union all
    select 'dim_products', (select count(*) from grocery_orders_db.analytics.dim_products), 2, 2
    union all
    select 'orders_current', (select count(*) from grocery_orders_db.analytics.orders_current), 2, 3
    union all
    select 'fact_order_items', (select count(*) from grocery_orders_db.analytics.fact_order_items), 3, 4
    union all
    select 'duplicate_fact_keys', (select count(*) - count(distinct line_id) from grocery_orders_db.analytics.fact_order_items), 0, 0
    union all
    select 'missing_customers', (select count(*) from grocery_orders_db.analytics.orders_current o left join grocery_orders_db.analytics.dim_customers c on o.customer_id = c.customer_id where c.customer_id is null), 0, 0
    union all
    select 'missing_orders', (select count(*) from grocery_orders_db.analytics.fact_order_items f left join grocery_orders_db.analytics.orders_current o on f.order_id = o.order_id where o.order_id is null), 0, 0
    union all
    select 'missing_products', (select count(*) from grocery_orders_db.analytics.fact_order_items f left join grocery_orders_db.analytics.dim_products p on f.product_id = p.product_id where p.product_id is null), 0, 0
    union all
    select 'delivered_orders', (select coalesce(sum(order_count), 0) from grocery_orders_db.analytics.order_counts_by_status where status = 'DELIVERED'), 1, 3
    union all
    select 'jan_10_sales', (select sum(revenue) from grocery_orders_db.analytics.daily_sales where order_date = '2026-01-10'), 9.25, 12.75
    union all
    select 'total_sales', (select sum(revenue) from grocery_orders_db.analytics.daily_sales), 9.25, 19.5
)
select metric, actual, expected_b1, iff(actual = expected_b1, 'PASS', 'FAIL') as b1_result,
       expected_b2, iff(actual = expected_b2, 'PASS', 'FAIL') as b2_result
from checks
order by metric;
