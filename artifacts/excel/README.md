# Ghost Warehouse — Executive Operations Intelligence (Excel)
 
**Version:** 1.3 · **Export date:** 2026-12-08 · **Status:** review candidate, native Microsoft Excel acceptance pending.

The workbook is a self-contained, macro-free .xlsx export. It does not contact Neon, GitHub, or the web application when opened. All operational and financial data are synthetic. The export date is not the date of the underlying observations (2025-12-01 through 2026-01-30).

## Workbook capabilities

14 worksheets, five charts, four policy selections, 383 source records across five datasets. Dashboard and Daily Trends use a shared policy selection; Management Scorecard offers editable illustrative targets; Financial What-If provides revenue, cost and fixed-expense adjustments and a 25-case sensitivity matrix. Daily Diagnostics tracks daily exceptions against five illustrative targets, negative modeled income and changes in closing backlog. Alternative policy arms must not be summed. Inventory and backlog are point-in-time snapshots. Procurement commitments are not cash expenses. Modeled income is not realized profit.

## Download status

The binary review candidate must be uploaded unchanged as `Ghost_Warehouse_Executive_Operations_v1.3.xlsx` in this directory. Check the SHA-256 against source_manifest.json before release. Until it is present and verified, the website does not offer a download.

## Desktop acceptance checklist

- Open in Microsoft Excel and confirm no repair or external-link prompts.
- Select each of the four policies; confirm dashboard, daily charts and management scorecard update.
- Set financial assumptions to zero: adjusted income must equal historical income. Test nonzero assumptions and reset.
- Change a target to force a variance status change; restore the defaults.
- Confirm the Validation sheet has no failures and unavailable metrics stay blank or explicitly unavailable.
- Save a copy, reopen, and verify formulas and charts persist.

Source: [published BI v1 extracts](https://github.com/vmtl/ghost-warehouse-bi/tree/0ebd319fb56546ef29b57318d71f83222664e540/data/public/v1). See [data dictionary](https://github.com/vmtl/ghost-warehouse-bi/blob/0ebd319fb56546ef29b57318d71f83222664e540/docs/data_dictionary.md). No live database changes are required.
