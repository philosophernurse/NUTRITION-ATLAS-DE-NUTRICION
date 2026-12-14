// Focused, deterministic reproduction of guest portion and missing-data behavior.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import {randomUUID} from 'node:crypto';
const store = new Map();
const context = {window: {}, URL, location: {origin:'https://example.test'}, crypto:{randomUUID},
  localStorage:{getItem:k=>store.get(k)??null,setItem:(k,v)=>store.set(k,v),removeItem:k=>store.delete(k)}};
vm.runInNewContext(fs.readFileSync(new URL('../web/guest-journal.js',import.meta.url),'utf8'),context);
const journal = context.window.atlasGuestJournal;
const day = '2026-01-01';
const nutrient = (id,unit,amount)=>({nutrient_id:id,name:'Fixture nutrient',unit,amount_per_100g:amount});
async function add(id, nutrients, grams='50', eaten_on=day) {
  journal.select({snapshot_id:id,fdc_id:id,description:'Synthetic fixture — not USDA data',payload_sha256:'a'.repeat(64),nutrients});
  return journal.request('/api/intake',{method:'POST',body:JSON.stringify({snapshot_id:id,grams,eaten_on})});
}
let summary = await journal.request('/api/intake/summary?day='+day,{});
assert.equal(summary.entry_count,0);assert.equal(summary.status,'no_entries');
await add(1,[nutrient(1,'g',0),nutrient(2,'mg',10),nutrient(1008,'kcal',200)]);
await add(2,[nutrient(1,'g',null),nutrient(2,'g',4),nutrient(1008,'kcal',null)]);
summary = await journal.request('/api/intake/summary?day='+day,{});
const zero=summary.nutrients.find(n=>n.nutrient_id===1);
assert.equal(zero.measured_total,0);assert.equal(zero.missing_entries,1);assert.equal(zero.coverage,'partial');
assert.equal(summary.nutrients.filter(n=>n.nutrient_id===2).length,2,'Different units must never be added');
const mg=summary.nutrients.find(n=>n.nutrient_id===2&&n.unit==='mg');assert.equal(mg.measured_total,5);
const energy=await journal.request('/api/intake/energy?day='+day,{});
assert.equal(energy.measured_kcal,'100');assert.equal(energy.missing_entries,1);
const entries=await journal.request('/api/intake?day='+day,{});
assert.equal(entries[0].payload_sha256,'a'.repeat(64));
await assert.rejects(()=>add(3,[],0));
await assert.rejects(()=>add(3,[],50,'2026-02-31'));
await assert.rejects(()=>add(3,[],50,'2099-01-01'));
assert.equal((await journal.request('/api/intake?day=2025-12-31',{})).length,0);
await add(3,[nutrient(1,'g','NaN'),nutrient(2,'mg',''),nutrient(1008,'kcal',-1)]);
assert.equal((await journal.request('/api/intake/energy?day='+day,{})).missing_entries,2);
console.log('PASS guest journal: portion scaling, zero/missing, mixed units, provenance, invalid dates/grams, day isolation and energy coverage');
