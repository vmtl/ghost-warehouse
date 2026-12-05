import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,existsSync} from 'node:fs';
import {modules} from '../app/command-center/modules.ts';
import {aggregate} from '../app/archived-operations/model.ts';
const s=JSON.parse(readFileSync(new URL('../app/portfolio/experiment-snapshot.json',import.meta.url),'utf8'));
test('command center navigation is unique and local routes exist',()=>{assert.equal(new Set(modules.map(m=>m.key)).size,modules.length);for(const m of modules){if(m.href.startsWith('/'))assert.ok(existsSync(new URL('../app'+m.href.split('#')[0]+'/page.tsx',import.meta.url)),m.href);else assert.ok(m.href.startsWith('https://github.com/vmtl/ghost-warehouse/'));}});
test('overview metrics reconcile to preserved experiment totals',()=>{assert.equal(aggregate(s.receiving.optimized,'orders'),10517);assert.equal(aggregate(s.receiving.optimized,'shipped'),5681);assert.equal(aggregate(s.receiving.optimized,'received'),22501);assert.equal(aggregate(s.receiving.optimized,'backlog'),4836);assert.equal(aggregate(s.replenishment.static,'shipped'),2371);assert.equal(aggregate(s.replenishment.predictive,'shipped'),2157);});
