CREATE OR REPLACE VIEW ghost.receiving_daily_metrics AS
SELECT (r.received_at AT TIME ZONE 'America/Chicago')::date AS operating_date,
count(*)::bigint AS receipt_lines,
sum(r.quantity_received)::bigint AS units_received,
count(DISTINCT r.location_id)::bigint AS destination_locations,
coalesce(sum(r.quantity_received) FILTER (WHERE (r.received_at AT TIME ZONE 'America/Chicago')::date > po.expected_delivery_on),0)::bigint AS late_received_units
FROM ghost.inbound_receipts r
JOIN ghost.purchase_order_lines l ON l.purchase_order_line_id=r.purchase_order_line_id
JOIN ghost.purchase_orders po ON po.purchase_order_id=l.purchase_order_id
GROUP BY (r.received_at AT TIME ZONE 'America/Chicago')::date;

CREATE OR REPLACE VIEW ghost.receiving_po_status AS
SELECT po.purchase_order_id,po.po_number,po.supplier_id,po.expected_delivery_on,po.status,
sum(l.quantity_ordered)::bigint AS units_ordered,
coalesce(sum(rec.units_received),0)::bigint AS units_received,
greatest(sum(l.quantity_ordered)-coalesce(sum(rec.units_received),0),0)::bigint AS units_outstanding
FROM ghost.purchase_orders po
JOIN ghost.purchase_order_lines l ON l.purchase_order_id=po.purchase_order_id
LEFT JOIN (SELECT purchase_order_line_id,sum(quantity_received)::bigint AS units_received FROM ghost.inbound_receipts GROUP BY purchase_order_line_id) rec
ON rec.purchase_order_line_id=l.purchase_order_line_id
GROUP BY po.purchase_order_id,po.po_number,po.supplier_id,po.expected_delivery_on,po.status;

CREATE OR REPLACE VIEW ghost.receiving_dashboard_summary AS
SELECT (SELECT count(*) FROM ghost.inbound_receipts)::bigint AS receipt_lines,
(SELECT coalesce(sum(quantity_received),0) FROM ghost.inbound_receipts)::bigint AS units_received,
(SELECT count(DISTINCT location_id) FROM ghost.inbound_receipts)::bigint AS destination_locations,
(SELECT coalesce(sum(units_outstanding),0) FROM ghost.receiving_po_status)::bigint AS outstanding_units,
(SELECT count(*) FROM ghost.receiving_po_status WHERE units_outstanding>0 AND expected_delivery_on<CURRENT_DATE)::bigint AS overdue_purchase_orders;