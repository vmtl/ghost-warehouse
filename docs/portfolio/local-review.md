# Local review and reproduction

## Requirements

- Git and Node.js 22 (package engines allow >=22 and <25).
- Network access for installing npm dependencies.
- Optional Python 3.11 for the regression suite.
- Optional Chromium via Playwright for browser acceptance.

No Neon connection, database password, Vercel account or paid service is needed to review the archived application. The public repository's release candidate branch is `portfolio/data-engineering-explorer` until the consolidated pull request is merged. Use the default branch after the release is confirmed.

## Start the archived application

```bash
git clone --branch portfolio/data-engineering-explorer https://github.com/vmtl/ghost-warehouse.git
cd ghost-warehouse
npm install --no-audit --no-fund
npm run build
npm run start -- --hostname 127.0.0.1 --port 3100
```

Open http://127.0.0.1:3100/ or http://127.0.0.1:3100/command-center. These commands work in PowerShell as well as a POSIX shell. Leave the server terminal open while reviewing pages. Press Ctrl+C to stop it. For development use `npm run dev` instead. The repository has no committed npm lockfile at this checkpoint; direct package versions are pinned, but transitive dependency resolution may vary.

## Analytical tests

Run from the repository root with Node 22:

```bash
node --experimental-strip-types --test tests/archive_dashboard.test.mjs tests/command_center.test.mjs tests/pipeline_control.test.mjs tests/inventory_intelligence.test.mjs tests/receiving_intelligence.test.mjs tests/financial_intelligence.test.mjs tests/predictive_research.test.mjs tests/research_library.test.mjs tests/evidence_integrity.test.mjs
npm run typecheck
```

Run the Python suite with the same dependency used in CI:

```bash
python -m pip install "psycopg[binary]==3.3.9"
python -m unittest discover -s tests -v
```

The portable engineering example is validated in SQLite, not against a live PostgreSQL server. Some historical database-dependent tests or commands have additional requirements. The local archive instructions do not provision or initialize those databases.

## Browser review and screenshots

With the built server already running in a separate terminal:

```bash
npm install --no-save --package-lock=false --no-audit --no-fund playwright@1.56.1
npx playwright install chromium
node tests/layout_review.mjs
```

On supported Ubuntu CI runners, the workflow installs operating-system dependencies with `npx playwright install --with-deps chromium` (Ubuntu 24.04). Do not assume that an arbitrary newer distribution supports the pinned Playwright version. The acceptance suite writes viewport captures to `layout-review/`. It checks 11 routes at 1440, 768, 390 and 320 pixels, selected interaction assertions, downloads, runtime errors and the masthead transition.

The [passed pre-masthead browser artifact](https://github.com/vmtl/ghost-warehouse/actions/runs/47369790597/artifacts/15859074052) contains 44 real viewport captures from commit `a0cdb10`. It may require GitHub sign-in and expires under GitHub artifact retention. It is not a screenshot of the latest branding. Current screenshots can be regenerated locally or downloaded from the [web validation workflow](https://github.com/vmtl/ghost-warehouse/actions/workflows/web_validation.yml) after the relevant run finishes.

## Safe scope

Do not set a production DATABASE_URL to review the archive. Live operational reporting and historical database replay require separately configured, isolated environments. See [historical setup and implementation notes](development-history.md) and the [deployment document](../web-deployment.md), not as a promise of a verified clean-room database installation.
