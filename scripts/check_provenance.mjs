import vm from 'node:vm';
import fs from 'node:fs';
import assert from 'node:assert/strict';
const c={window:{},URL};
vm.runInNewContext(fs.readFileSync(new URL('../web/evidence-provenance.js',import.meta.url),'utf8'),c);
const gate=c.window.atlasEvidenceProvenance;
for(const r of [{},{source_url:'javascript:alert(1)',citation:'x'},
 {source_url:'https://example.test'},{source_url:'https://user:pass@example.test',citation:'x'}])assert.equal(gate(r),'missing');
assert.equal(gate({source_url:'https://example.test/source',citation:'Synthetic citation'}),'supplied_unverified');
console.log('PASS provenance gate: missing/unsafe sources withheld; supplied citations never labeled validated');
