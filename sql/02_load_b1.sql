use warehouse grocery_orders_wh;
use database grocery_orders_db;
use schema raw;

copy into customers from @grocery_stage
    files = ('b1_customers.csv') on_error = 'ABORT_STATEMENT';

copy into products from @grocery_stage
    files = ('b1_products.csv') on_error = 'ABORT_STATEMENT';

copy into orders from @grocery_stage
    files = ('b1_orders.csv') on_error = 'ABORT_STATEMENT';

copy into order_items from @grocery_stage
    files = ('b1_order_items.csv') on_error = 'ABORT_STATEMENT';
