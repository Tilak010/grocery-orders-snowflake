-- Run under the project owner role. Existing objects and rows are preserved.
create warehouse if not exists grocery_orders_wh
    warehouse_size = 'XSMALL' auto_suspend = 60 auto_resume = true initially_suspended = true;
create database if not exists grocery_orders_db;
use warehouse grocery_orders_wh;
use database grocery_orders_db;
create schema if not exists raw;
create schema if not exists analytics;
use schema raw;

create file format if not exists grocery_csv
    type = csv skip_header = 1 field_optionally_enclosed_by = '"'
    timestamp_format = 'YYYY-MM-DD HH24:MI:SS' date_format = 'YYYY-MM-DD';
create stage if not exists grocery_stage
    file_format = (format_name = 'GROCERY_ORDERS_DB.RAW.GROCERY_CSV');

create table if not exists raw.customers (
    customer_id varchar not null,
    customer_name varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists analytics.dim_customers (
    customer_id varchar not null,
    customer_name varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists raw.products (
    product_id varchar not null,
    product_name varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists analytics.dim_products (
    product_id varchar not null,
    product_name varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists raw.orders (
    order_id varchar not null,
    customer_id varchar not null,
    order_date date not null,
    status varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists analytics.orders_current (
    order_id varchar not null,
    customer_id varchar not null,
    order_date date not null,
    status varchar not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists raw.order_items (
    line_id varchar not null,
    order_id varchar not null,
    product_id varchar not null,
    quantity number(10,0) not null,
    unit_price number(12,2) not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);

create table if not exists analytics.fact_order_items (
    line_id varchar not null,
    order_id varchar not null,
    product_id varchar not null,
    quantity number(10,0) not null,
    unit_price number(12,2) not null,
    source_ts timestamp_ntz not null,
    revision number(10,0) not null
);
