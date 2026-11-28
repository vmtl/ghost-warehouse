-- Apply after 009; preserves existing operating history.
BEGIN;
SELECT pg_advisory_xact_lock(612006);
ALTER TABLE ghost.daily_operations
 ADD COLUMN units_received bigint NOT NULL DEFAULT 0 CHECK (units_received >= 0),
 ADD COLUMN units_deferred_receiving bigint NOT NULL DEFAULT 0 CHECK (units_deferred_receiving >= 0),
 ADD COLUMN purchase_orders_created integer NOT NULL DEFAULT 0 CHECK (purchase_orders_created >= 0),
 ADD COLUMN units_ordered bigint NOT NULL DEFAULT 0 CHECK (units_ordered >= 0),
 ADD COLUMN purchase_value numeric(16,2) NOT NULL DEFAULT 0 CHECK (purchase_value >= 0),
 ADD COLUMN suppliers_deferred integer CHECK (suppliers_deferred >= 0);
-- Find the original inventory reconciliation constraint without assuming its auto-generated name.
DO $$
DECLARE old_name text; matches integer;
BEGIN
 SELECT count(*), min(conname::text) INTO matches, old_name
 FROM pg_constraint WHERE conrelid='ghost.daily_operations'::regclass AND contype='c'
 AND pg_get_constraintdef(oid) LIKE '%opening_inventory%'
 AND pg_get_constraintdef(oid) LIKE '%shipped_units%'
 AND pg_get_constraintdef(oid) LIKE '%closing_inventory%';
 IF matches <> 1 THEN RAISE EXCEPTION 'Expected one old inventory reconciliation constraint, found %', matches; END IF;
 EXECUTE format('ALTER TABLE ghost.daily_operations DROP CONSTRAINT %I',old_name);
END $$;
ALTER TABLE ghost.daily_operations ADD CONSTRAINT daily_inventory_reconciliation
 CHECK (opening_inventory + units_received - shipped_units = closing_inventory);
-- Historical purchasing was initialized separately on Nov 24; recover actual PO totals.
UPDATE ghost.daily_operations d SET purchase_orders_created=p.orders,
 units_ordered=p.units, purchase_value=p.value
FROM (SELECT po.ordered_on, count(DISTINCT po.purchase_order_id) AS orders,
 sum(l.quantity_ordered) AS units, sum(l.quantity_ordered*l.unit_cost) AS value
 FROM ghost.purchase_orders po JOIN ghost.purchase_order_lines l USING(purchase_order_id)
 GROUP BY po.ordered_on) p WHERE d.operating_date=p.ordered_on;
-- Prior backlog reasons were not recorded; leave them unknown until retried.
ALTER TABLE ghost.orders ADD COLUMN pending_reason text CHECK (pending_reason IN ('INSUFFICIENT_STOCK','PICKER_OR_CUTOFF'));
ALTER TABLE ghost.orders ADD CONSTRAINT pending_reason_status CHECK (pending_reason IS NULL OR status='BACKORDER');
CREATE UNIQUE INDEX purchase_receipt_movement_reference_unique ON ghost.inventory_movements(reference_id) WHERE reference_type='PURCHASE_RECEIPT';
COMMIT;
