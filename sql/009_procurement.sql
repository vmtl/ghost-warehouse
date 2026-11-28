-- Ghost Warehouse: procurement foundation. Apply after 008_supplier_assignments.sql.
BEGIN;
CREATE TABLE ghost.purchase_orders (
    purchase_order_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    po_number text NOT NULL UNIQUE,
    supplier_id bigint NOT NULL REFERENCES ghost.suppliers(supplier_id),
    ordered_on date NOT NULL,
    expected_delivery_on date NOT NULL CHECK (expected_delivery_on >= ordered_on),
    status text NOT NULL DEFAULT 'OPEN' CHECK (status IN ('OPEN','PARTIALLY_RECEIVED','RECEIVED','CANCELLED')),
    currency text NOT NULL DEFAULT 'USD' CHECK (currency = 'USD'),
    UNIQUE (supplier_id, ordered_on),
    UNIQUE (purchase_order_id, supplier_id)
);
CREATE TABLE ghost.purchase_order_lines (
    purchase_order_line_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    purchase_order_id bigint NOT NULL,
    supplier_id bigint NOT NULL,
    product_id bigint NOT NULL,
    quantity_ordered integer NOT NULL CHECK (quantity_ordered > 0),
    unit_cost numeric(12,2) NOT NULL CHECK (unit_cost >= 0),
    FOREIGN KEY (purchase_order_id, supplier_id) REFERENCES ghost.purchase_orders(purchase_order_id, supplier_id),
    FOREIGN KEY (product_id, supplier_id) REFERENCES ghost.product_suppliers(product_id, supplier_id),
    UNIQUE (purchase_order_id, product_id),
    UNIQUE (purchase_order_line_id, product_id)
);
CREATE TABLE ghost.inbound_receipts (
    receipt_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    receipt_code text NOT NULL UNIQUE,
    purchase_order_line_id bigint NOT NULL,
    product_id bigint NOT NULL,
    location_id bigint NOT NULL REFERENCES ghost.locations(location_id),
    quantity_received integer NOT NULL CHECK (quantity_received > 0),
    received_at timestamptz NOT NULL,
    movement_id bigint NOT NULL UNIQUE REFERENCES ghost.inventory_movements(movement_id),
    FOREIGN KEY (purchase_order_line_id, product_id) REFERENCES ghost.purchase_order_lines(purchase_order_line_id, product_id)
);
-- Derive received quantities rather than maintaining a second mutable counter.
CREATE VIEW ghost.purchase_line_balance AS
SELECT l.purchase_order_line_id, l.purchase_order_id, l.supplier_id, l.product_id,
       l.quantity_ordered, l.unit_cost,
       COALESCE(r.received, 0) AS quantity_received,
       l.quantity_ordered - COALESCE(r.received, 0) AS quantity_outstanding
FROM ghost.purchase_order_lines l
LEFT JOIN (SELECT purchase_order_line_id, SUM(quantity_received) AS received
           FROM ghost.inbound_receipts GROUP BY purchase_order_line_id) r
USING (purchase_order_line_id);
CREATE INDEX idx_po_due ON ghost.purchase_orders(status, expected_delivery_on);
CREATE INDEX idx_po_line_product ON ghost.purchase_order_lines(product_id);
CREATE INDEX idx_receipt_line ON ghost.inbound_receipts(purchase_order_line_id);
COMMIT;
