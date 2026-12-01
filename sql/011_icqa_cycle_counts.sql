-- ICQA audit history. Apply to isolated replay branches before enabling persistence.
CREATE TABLE IF NOT EXISTS ghost.icqa_cycle_counts (
    cycle_count_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    operating_date date NOT NULL,
    product_id bigint NOT NULL,
    location_id bigint NOT NULL,
    system_quantity integer NOT NULL CHECK (system_quantity >= 0),
    counted_quantity integer CHECK (counted_quantity >= 0),
    variance integer GENERATED ALWAYS AS (counted_quantity - system_quantity) STORED,
    status text NOT NULL DEFAULT 'PLANNED'
      CHECK (status IN ('PLANNED','PASS','INVESTIGATE','RESOLVED')),
    investigation_notes text,
    root_cause text,
    resolution text,
    counted_at timestamptz,
    resolved_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT icqa_unique_day_location UNIQUE (operating_date, product_id, location_id),
    CONSTRAINT icqa_status_consistency CHECK (
      (status = 'PLANNED' AND counted_quantity IS NULL AND counted_at IS NULL AND resolved_at IS NULL)
      OR (status = 'PASS' AND counted_quantity = system_quantity AND counted_at IS NOT NULL AND resolved_at IS NULL)
      OR (status = 'INVESTIGATE' AND counted_quantity IS NOT NULL AND counted_quantity <> system_quantity AND counted_at IS NOT NULL AND resolved_at IS NULL)
      OR (status = 'RESOLVED' AND counted_quantity IS NOT NULL AND counted_quantity <> system_quantity AND counted_at IS NOT NULL AND resolved_at IS NOT NULL AND resolution IS NOT NULL AND length(trim(resolution)) > 0)
    )
);
CREATE INDEX IF NOT EXISTS icqa_cycle_counts_status_date_idx
  ON ghost.icqa_cycle_counts (status, operating_date);
