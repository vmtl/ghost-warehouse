-- Tested in annual-performance-lab only. Apply to future annual branch after review.
CREATE INDEX order_lines_order_id_line_idx ON ghost.order_lines (order_id,order_line_id) INCLUDE (product_id,quantity);
