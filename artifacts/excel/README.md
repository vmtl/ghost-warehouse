# Ghost Warehouse — Executive Operations Intelligence (Excel)
 
**Version:** 2.0 · **Export date:** 2026-12-09 · **Status:** owner-tested Excel desktop release; saved package integrity verified.

The workbook is a self-contained, macro-free .xlsx export. It does not contact Neon, GitHub, or the web application when opened. All operational and financial data are synthetic. The export date is not the date of the underlying observations (2025-12-01 through 2026-01-30).

## Workbook capabilities

24 worksheets, 12 charts, four policy selections, 383 source records across five datasets. Dashboard and Daily Trends use a shared policy selection; Management Scorecard offers editable illustrative targets; Financial What-If provides revenue, cost and fixed-expense adjustments and a 25-case sensitivity matrix. Daily Diagnostics tracks daily exceptions against five illustrative targets, negative modeled income and changes in closing backlog. Alternative policy arms must not be summed. Inventory and backlog are point-in-time snapshots. Procurement commitments are not cash expenses. Modeled income is not realized profit.

## Download status

The binary review candidate must be uploaded unchanged as `Ghost_Warehouse_Executive_Operations_v2.0_Final.xlsx` in this directory. Check the SHA-256 against source_manifest.json before release. Until it is present and verified, the website does not offer a download.

## Desktop acceptance checklist

- Open in Microsoft Excel and confirm no repair or external-link prompts.
- Select each of the four policies; confirm dashboard, daily charts and management scorecard update.
- Set financial assumptions to zero: adjusted income must equal historical income. Test nonzero assumptions and reset.
- Change a target to force a variance status change; restore the defaults.
- Confirm the Validation sheet has no failures and unavailable metrics stay blank or explicitly unavailable.
- Save a copy, reopen, and verify formulas and charts persist.

Source: [published BI v1 extracts](https://github.com/vmtl/ghost-warehouse-bi/tree/0ebd319fb56546ef29b57318d71f83222664e540/data/public/v1). See [data dictionary](https://github.com/vmtl/ghost-warehouse-bi/blob/0ebd319fb56546ef29b57318d71f83222664e540/docs/data_dictionary.md). No live database changes are required.

## v2.0 acceptance evidence

The owner recreated the Scenario slicer using desktop Excel, reported a clean reopen and verified the corrected Period Explorer and dynamic Analyst Explorer. VBA development utilities configured protection and print layouts, and the final workbook was saved as macro-free XLSX. Package inspection verified 24 worksheets, 12 charts, seven tables, one PivotTable, four native slicer items (receiving optimized selected), 23 protected sheets, 17 navigation links, 24 print areas, zero cached formula errors and all 128 ZIP entry checksums. Pivot Analysis is intentionally unprotected. Physical print output and every possible input combination have not been independently tested. Some internal text retains review-candidate wording. Any future saved changes require recomputing the manifest.
