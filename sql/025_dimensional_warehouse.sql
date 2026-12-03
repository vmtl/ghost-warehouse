-- Dimensional warehouse prototype: isolated lab only, static Type 1 dimensions.
CREATE SCHEMA analytics;
CREATE TABLE analytics.dim_date (
 date_key date PRIMARY KEY, year_number integer NOT NULL, month_number integer NOT NULL,
 quarter_number integer NOT NULL, iso_week integer NOT NULL, iso_weekday integer NOT NULL,
 is_operating_day boolean NOT NULL
);
CREATE TABLE analytics.dim_product (
 product_key bigint PRIMARY KEY, sku text UNIQUE NOT NULL, product_name text,
 category_name text, brand_name text, unit_cost numeric, retail_price numeric,
 weight_kg numeric, package_volume_m3 numeric, active boolean
);
CREATE TABLE analytics.dim_location (
 location_key bigint PRIMARY KEY, location_code text UNIQUE NOT NULL, facility_code text,
 zone_code text, zone_type text, storage_type text, capacity_units integer,
 capacity_volume_m3 numeric, max_weight_kg numeric, active boolean, secure boolean
);
CREATE TABLE analytics.dim_customer (
 customer_key bigint PRIMARY KEY, customer_code text UNIQUE NOT NULL, customer_type text, channel text
);
CREATE TABLE analytics.dim_supplier (
 supplier_key bigint PRIMARY KEY, supplier_code text UNIQUE NOT NULL, supplier_name text,
 supplier_type text, lead_time_days integer
);
CREATE TABLE analytics.dim_employee (
 employee_key text PRIMARY KEY, department text, job_title text, shift text
);
CREATE TABLE analytics.fact_order_line (
 order_line_key bigint PRIMARY KEY, order_number text NOT NULL, source_line_code text UNIQUE NOT NULL,
 order_date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 customer_key bigint NOT NULL REFERENCES analytics.dim_customer,
 quantity integer NOT NULL CHECK(quantity>0), unit_price numeric NOT NULL, ordered_value numeric NOT NULL,
 currency text NOT NULL
);
CREATE TABLE analytics.fact_shipment_line (
 order_line_key bigint PRIMARY KEY REFERENCES analytics.fact_order_line,
 shipment_date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 customer_key bigint NOT NULL REFERENCES analytics.dim_customer,
 quantity integer NOT NULL CHECK(quantity>0), revenue numeric NOT NULL, modeled_cogs numeric NOT NULL,
 currency text NOT NULL
);
CREATE TABLE analytics.fact_inventory_movement (
 movement_key bigint PRIMARY KEY, date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 from_location_key bigint REFERENCES analytics.dim_location,
 to_location_key bigint REFERENCES analytics.dim_location,
 movement_type text NOT NULL, quantity integer NOT NULL CHECK(quantity>0),
 reference_type text, reference_id text,
 CHECK(from_location_key IS NOT NULL OR to_location_key IS NOT NULL)
);
CREATE TABLE analytics.fact_purchase_line (
 purchase_line_key bigint PRIMARY KEY, po_number text NOT NULL,
 ordered_date_key date NOT NULL REFERENCES analytics.dim_date,
 expected_date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 supplier_key bigint NOT NULL REFERENCES analytics.dim_supplier,
 quantity_ordered integer NOT NULL CHECK(quantity_ordered>0),
 unit_cost numeric NOT NULL, committed_value numeric NOT NULL, currency text NOT NULL
);
CREATE TABLE analytics.fact_receipt (
 receipt_key bigint PRIMARY KEY, receipt_code text UNIQUE NOT NULL,
 purchase_line_key bigint NOT NULL REFERENCES analytics.fact_purchase_line,
 receipt_date_key date NOT NULL REFERENCES analytics.dim_date,
 product_key bigint NOT NULL REFERENCES analytics.dim_product,
 supplier_key bigint NOT NULL REFERENCES analytics.dim_supplier,
 location_key bigint NOT NULL REFERENCES analytics.dim_location,
 movement_key bigint UNIQUE NOT NULL REFERENCES analytics.fact_inventory_movement,
 quantity_received integer NOT NULL CHECK(quantity_received>0)
);
CREATE TABLE analytics.fact_pick_task (
 pick_task_key text PRIMARY KEY, order_number text NOT NULL,
 shipment_date_key date NOT NULL REFERENCES analytics.dim_date,
 employee_key text NOT NULL REFERENCES analytics.dim_employee,
 estimated_route_ft numeric NOT NULL, estimated_pick_minutes numeric NOT NULL
);
CREATE TABLE analytics.fact_daily_operations (
 date_key date PRIMARY KEY REFERENCES analytics.dim_date,
 opening_inventory bigint NOT NULL, closing_inventory bigint NOT NULL,
 opening_backlog integer NOT NULL, closing_backlog integer NOT NULL,
 new_orders integer NOT NULL, shipped_orders integer NOT NULL, shipped_units bigint NOT NULL,
 received_units bigint NOT NULL, deferred_units bigint NOT NULL, purchase_orders integer NOT NULL,
 ordered_units bigint NOT NULL, procurement_commitments numeric NOT NULL
);
CREATE INDEX fact_order_date_product_idx ON analytics.fact_order_line(order_date_key,product_key);
CREATE INDEX fact_shipment_date_product_idx ON analytics.fact_shipment_line(shipment_date_key,product_key);
CREATE INDEX fact_movement_date_product_idx ON analytics.fact_inventory_movement(date_key,product_key);
CREATE INDEX fact_receipt_date_supplier_idx ON analytics.fact_receipt(receipt_date_key,supplier_key);
CREATE INDEX fact_purchase_date_supplier_idx ON analytics.fact_purchase_line(ordered_date_key,supplier_key);
CREATE INDEX fact_pick_date_employee_idx ON analytics.fact_pick_task(shipment_date_key,employee_key);
