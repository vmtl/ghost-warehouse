-- Report overdue purchase orders as of the latest completed operating date.
-- An initialized database has no reporting date; overdue count is zero until operations begin.
CREATE OR REPLACE VIEW ghost.receiving_dashboard_summary AS
SELECT ( SELECT count(*) AS count
           FROM ghost.inbound_receipts) AS receipt_lines,
    ( SELECT COALESCE(sum(inbound_receipts.quantity_received), 0::bigint) AS "coalesce"
           FROM ghost.inbound_receipts) AS units_received,
    ( SELECT count(DISTINCT inbound_receipts.location_id) AS count
           FROM ghost.inbound_receipts) AS destination_locations,
    (( SELECT COALESCE(sum(receiving_po_status.units_outstanding), 0::numeric) AS "coalesce"
           FROM ghost.receiving_po_status))::bigint AS outstanding_units,
    ( SELECT count(*) AS count
           FROM ghost.receiving_po_status
          WHERE receiving_po_status.units_outstanding > 0 AND receiving_po_status.expected_delivery_on < (SELECT max(operating_date) FROM ghost.daily_operations)) AS overdue_purchase_orders;
