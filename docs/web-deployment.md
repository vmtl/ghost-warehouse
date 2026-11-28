# Public reporting application

The root Next.js application is separate from the Python simulation and the existing Streamlit dashboard. It uses the server-only REPORTING_DATABASE_URL for ghost_web_app, scoped to the reporting schema. Never use the operational DATABASE_URL in Vercel.

## Local development

Use Node 22, run npm install, and create an ignored .env.local containing REPORTING_DATABASE_URL (the pooled connection URI for ghost_web_app). Run npm run dev. Without credentials, the pages report an unavailable state instead of showing fabricated values.

## Vercel

Select the existing Ghost Warehouse project connected to vmtl/ghost-warehouse. Framework: Next.js; root: repository root; Node 22; standard install/build settings. Add REPORTING_DATABASE_URL as a sensitive production environment variable. Use the pooled connection from the Neon Connect dialog, selecting ghost_web_app and neondb. Redeploy main. Do not add owner credentials or use NEXT_PUBLIC_ for this variable.

Validate /, /inventory, /fulfillment, /procurement, /workforce, /engineering, /case-studies, and /api/reporting. The public API returns aggregates and up to 90 completed daily summaries only. The website is a read-only reporting application, not an operational control interface. A GitHub Actions build runs on web changes.

## Known limitations

Initial data-generating scheduled run has not yet been verified. Staffing reflects roster counts, not attendance or labor productivity. Case studies are intentionally unpublished until independently investigated. The reporting UI includes daily history up to 90 dates and charts up to 30 dates. The Python simulation remains unchanged.
