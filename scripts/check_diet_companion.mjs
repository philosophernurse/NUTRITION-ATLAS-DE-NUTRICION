// Diet Record Companion: ships empty, keeps data on-device, and stays CSP-compatible.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
const read = p => fs.readFileSync(new URL(p, import.meta.url), 'utf8');
const html = read('../web/diet-record-companion.html');
const js = read('../web/diet-record-companion.js');
assert.ok(!/<script(?![^>]*\bsrc=)[^>]*>/i.test(html), 'no inline <script> (CSP script-src self)');
assert.ok(!/\sstyle=/i.test(html) && !/\sstyle=/i.test(js.replace(/<style>.*?<\/style>/s, '')), 'no inline style attributes (CSP style-src self)');
assert.ok(!/\son[a-z]+=/i.test(html), 'no inline event handlers');
assert.ok(!/fetch\(|XMLHttpRequest|sendBeacon/.test(js), 'companion never sends entries to a server');
const ctx = {window: {}, document: {readyState: 'loading', addEventListener() {}}, localStorage: {getItem: () => null, setItem() {}}, console};
vm.runInNewContext(js, ctx);
const {defaultState, validRecord} = ctx.window.dietRecordCompanion;
for (const n of defaultState.nutrients) assert.equal(n.actual, null, `nutrient ${n.id} ships empty`);
for (const g of defaultState.foodGroups) { assert.equal(g.actual, null, `group ${g.id} ships empty`); assert.equal(g.goal, null, `goal ${g.id} ships empty`); }
for (const [k, v] of Object.entries(defaultState.profile)) if (!['activity', 'smokingStatus', 'daysRecorded', 'referenceSet'].includes(k)) assert.equal(v, '', `profile.${k} ships empty`);
for (const [k, v] of Object.entries(defaultState.rde)) assert.equal(v, '', `rde.${k} ships empty`);
assert.equal(validRecord({profile: {}, nutrients: [{id: 'x', actual: -1}], foodGroups: []}), false, 'negative values rejected');
assert.equal(validRecord({profile: {}, nutrients: [{id: 'x', actual: 5}], foodGroups: [{id: 'g', actual: 1, goal: 2}]}), true);
assert.equal(validRecord({profile: {weightLb: -1}, nutrients: [], foodGroups: []}), false, 'negative profile values rejected');
assert.equal(validRecord({profile: {recordStart: '2026-12-20', recordEnd: '2026-12-10'}, nutrients: [], foodGroups: []}), false, 'reversed dates rejected');
assert.equal(validRecord({profile: {}, nutrients: [{id: 'x', actual: 5}, {id: 'x', actual: 6}], foodGroups: []}), false, 'duplicate nutrient IDs rejected');
assert.equal(validRecord({profile: {weightLb: 150}, rde: {humanApproval: 'x'.repeat(4001)}, nutrients: [], foodGroups: []}), false, 'oversized RDE fields rejected');
assert.ok(js.includes("if (/^\\s*[=+\\-@]/.test(s)"), 'CSV formula guard covers leading whitespace');
console.log('PASS diet record companion: empty defaults, device-only storage, CSP-compatible markup');
