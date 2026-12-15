use warehouse grocery_orders_wh;
use database grocery_orders_db;
use schema analytics;

-- Select one current source version per business key across all loaded batches.
-- Exact retransmissions share a version and have identical business values.
begin transaction;

merge into grocery_orders_db.analytics.dim_customers as t
using (
    select trim(customer_id) as customer_id,
           trim(customer_name) as customer_name,
           source_ts,
           revision
    from grocery_orders_db.raw.customers
    qualify row_number() over (
        partition by trim(customer_id) order by source_ts desc, revision desc
    ) = 1
) as s on t.customer_id = s.customer_id
when matched and (s.source_ts > t.source_ts or
    (s.source_ts = t.source_ts and s.revision > t.revision)) then update all by name
when not matched then insert all by name;

merge into grocery_orders_db.analytics.dim_products as t
using (
    select trim(product_id) as product_id,
           trim(product_name) as product_name,
           source_ts,
           revision
    from grocery_orders_db.raw.products
    qualify row_number() over (
        partition by trim(product_id) order by source_ts desc, revision desc
    ) = 1
) as s on t.product_id = s.product_id
when matched and (s.source_ts > t.source_ts or
    (s.source_ts = t.source_ts and s.revision > t.revision)) then update all by name
when not matched then insert all by name;

merge into grocery_orders_db.analytics.orders_current as t
using (
    select trim(order_id) as order_id,
           trim(customer_id) as customer_id,
           order_date,
           upper(trim(status)) as status,
           source_ts,
           revision
    from grocery_orders_db.raw.orders
    qualify row_number() over (
        partition by trim(order_id) order by source_ts desc, revision desc
    ) = 1
) as s on t.order_id = s.order_id
when matched and (s.source_ts > t.source_ts or
    (s.source_ts = t.source_ts and s.revision > t.revision)) then update all by name
when not matched then insert all by name;

merge into grocery_orders_db.analytics.fact_order_items as t
using (
    select trim(line_id) as line_id,
           trim(order_id) as order_id,
           trim(product_id) as product_id,
           quantity,
           unit_price,
           source_ts,
           revision
    from grocery_orders_db.raw.order_items
    qualify row_number() over (
        partition by trim(line_id) order by source_ts desc, revision desc
    ) = 1
) as s on t.line_id = s.line_id
when matched and (s.source_ts > t.source_ts or
    (s.source_ts = t.source_ts and s.revision > t.revision)) then update all by name
when not matched then insert all by name;

commit;
