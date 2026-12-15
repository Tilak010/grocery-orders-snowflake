use warehouse grocery_orders_wh;
use database grocery_orders_db;
use schema analytics;

-- The price belongs to the sale. Current order status determines eligibility.
create or replace view grocery_orders_db.analytics.delivered_lines as
select o.order_date, f.line_id, f.product_id, f.quantity,
       f.quantity * f.unit_price as line_revenue
from grocery_orders_db.analytics.fact_order_items f
join grocery_orders_db.analytics.orders_current o on o.order_id = f.order_id
where o.status = 'DELIVERED';

create or replace view grocery_orders_db.analytics.daily_sales as
select order_date, sum(line_revenue) as revenue
from grocery_orders_db.analytics.delivered_lines
group by order_date;

create or replace view grocery_orders_db.analytics.top_products as
select p.product_id, p.product_name, sum(d.quantity) as units_sold,
       sum(d.line_revenue) as revenue,
       dense_rank() over (order by sum(d.line_revenue) desc) as revenue_rank
from grocery_orders_db.analytics.delivered_lines d
join grocery_orders_db.analytics.dim_products p on d.product_id = p.product_id
group by p.product_id, p.product_name;

create or replace view grocery_orders_db.analytics.order_counts_by_status as
select status, count(*) as order_count
from grocery_orders_db.analytics.orders_current
group by status;
