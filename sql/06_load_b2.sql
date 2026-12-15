use warehouse grocery_orders_wh;
use database grocery_orders_db;
use schema raw;

copy into orders from @grocery_stage
    files = ('b2_orders.csv') on_error = 'ABORT_STATEMENT';

copy into order_items from @grocery_stage
    files = ('b2_order_items.csv') on_error = 'ABORT_STATEMENT';
