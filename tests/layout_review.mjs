import {chromium} from 'playwright';
import assert from 'node:assert/strict';
import {mkdir,readFile} from 'node:fs/promises';
const base=process.env.BASE_URL||'http://127.0.0.1:3100';
const routes=['/','/portfolio','/command-center','/archived-operations','/data-engineering','/pipeline-control','/inventory-intelligence','/receiving-intelligence','/financial-intelligence','/predictive-research','/research-library'];
const output='layout-review';await mkdir(output,{recursive:true});
const browser=await chromium.launch({headless:true});const errors=[];
try{
for(const width of [1440,768,390,320]){
const ctx=await browser.newContext({viewport:{width,height:width>900?1000:844},deviceScaleFactor:1,acceptDownloads:true});const page=await ctx.newPage();page.on('pageerror',e=>errors.push(page.url()+': '+e.message));
for(const path of routes){const resp=await page.goto(base+path,{waitUntil:'networkidle'});assert.equal(resp?.status(),200,path);assert.equal(await page.locator('h1').count(),1,path+' h1');assert.equal(await page.locator('main').count(),1,path+' main');const sizes=await page.evaluate(()=>({viewport:document.documentElement.clientWidth,document:document.documentElement.scrollWidth}));await page.screenshot({path:output+'/'+width+'-'+(path==='/'?'home':path.slice(1))+'.png',fullPage:false});assert.ok(sizes.document<=sizes.viewport+2,path+' at '+width+'px overflow '+JSON.stringify(sizes));if(!['/','/portfolio','/command-center'].includes(path)){assert.equal(await page.getByRole('navigation',{name:'Archive workspace modules'}).locator('[aria-current=page]').count(),1,path+' active nav');}console.log('PASS layout '+width+' '+path);}
await ctx.close();
}
const ctx=await browser.newContext({viewport:{width:390,height:844},acceptDownloads:true});const page=await ctx.newPage();page.on('pageerror',e=>errors.push(page.url()+': '+e.message));
await page.goto(base+'/command-center',{waitUntil:'networkidle'});await page.getByRole('button',{name:'Show navigation'}).click();assert.equal(await page.getByRole('button',{name:'Hide navigation'}).getAttribute('aria-expanded'),'true');await page.getByRole('combobox',{name:'Experiment',exact:true}).selectOption('replenishment');await page.getByRole('combobox',{name:'Scenario',exact:true}).selectOption('a');assert.ok((await page.locator('main').innerText()).includes('2,371'));
await page.goto(base+'/receiving-intelligence',{waitUntil:'networkidle'});await page.getByRole('button',{name:'Last 7 operating days'}).click();assert.ok((await page.locator('main').innerText()).includes('7 matched operating days selected'));const [download]=await Promise.all([page.waitForEvent('download'),page.getByRole('button',{name:'Export matched CSV'}).click()]);const csv=await readFile(await download.path(),'utf8');assert.equal(csv.trimEnd().split(/\r?\n/).length,15);
await page.goto(base+'/inventory-intelligence',{waitUntil:'networkidle'});await page.getByLabel('Enter a hypothetical counted quantity').fill('3');assert.ok((await page.locator('main').innerText()).includes('Shortage'));
await page.goto(base+'/predictive-research',{waitUntil:'networkidle'});await page.getByRole('button',{name:'Final 6 operating days'}).click();assert.ok((await page.locator('main').innerText()).includes('6 matched operating days selected'));
await page.goto(base+'/research-library',{waitUntil:'networkidle'});await page.getByRole('combobox',{name:'Category',exact:true}).selectOption('Data science');assert.ok((await page.locator('main').innerText()).includes('1 of 8 records'));
assert.deepEqual(errors,[]);console.log('PASS mobile navigation, selectors, CSV, variance and research filtering');await ctx.close();
}finally{await browser.close();}
