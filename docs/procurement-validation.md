# Procurement validation

2026-11-28: executed the committed redistributed procurement function's query body against Neon (read-only, not installed function).

| Budget | Demand factor | Receipt fraction | Safety days | Spend | Candidate SKUs |
|---:|---:|---:|---:|---:|---:|
|0|1.5|0.5|7|0|916|
|250000|1|1|0|0|0|
|250000|1.5|0.5|7|249967.93|916|
|100|1.5|0.5|0|0|916|
|-1|1|0.5|0|0|0|
|1000000|2|0|0|999998.50|1212|

All six returned zero duplicate SKUs, invalid allocated quantities and positive supplier baskets below minimum. Nonnegative budgets were respected. Negative input currently returns no rows, not an explicit error; API must reject invalid inputs. Greedy supplier-group allocation is not globally optimal. Safety buffer depends on history. These checks do not prove fulfillment improvement or validate function installation, grants, API or UI. Production unchanged.
