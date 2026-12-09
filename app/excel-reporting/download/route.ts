import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { join } from 'node:path';
import manifest from '../../../artifacts/excel/source_manifest.json';
export const dynamic = 'force-static';
export function GET() {
  try {
    const bytes = readFileSync(join(process.cwd(), 'artifacts', 'excel', manifest.workbook));
    if (bytes.length !== manifest.workbook_bytes || createHash('sha256').update(bytes).digest('hex') !== manifest.workbook_sha256) throw new Error('integrity mismatch');
    return new Response(new Uint8Array(bytes), {headers:{'Content-Type':'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','Content-Disposition':'attachment; filename="'+manifest.workbook+'"','X-Content-Type-Options':'nosniff'}});
  } catch { return new Response('Workbook publication pending.', {status:404}); }
}
