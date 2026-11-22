// Focused language-controller check; real layout/accessibility need browser review.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
function element(tag='div') {
 return {tag,childNodes:[],dataset:{},events:{},firstChild:null,append(child){this.childNodes.push(child);this.firstChild=this.childNodes[0];},
 replaceChildren(...children){this.childNodes=children;this.firstChild=children[0]??null;},
 setAttribute(k,v){this[k]=v;},addEventListener(k,v){this.events[k]=v;}};
}
const inventory=JSON.parse(fs.readFileSync(new URL('../FEATURE_INVENTORY.json',import.meta.url)));
for(const language of inventory.languages){
 const picker=element(),nav=element(),original=element('text');nav.append(original);nav.dataset.atlasCopy='journal';
 const document={documentElement:{lang:'en'},querySelector:()=>null,
  querySelectorAll:s=>s==='[data-atlas-language]'?[picker]:s==='[data-atlas-copy]'?[nav]:[],
  createElement:element,addEventListener(){},dispatchEvent(){}};
 const store=new Map();
 const context={window:{},document,URL,location:{href:'https://example.test/?lang='+language.code},
  history:{replaceState(){}},Event:class{},localStorage:{getItem:k=>store.get(k)??null,setItem:(k,v)=>store.set(k,v)}};
 vm.runInNewContext(fs.readFileSync(new URL('../web/atlas-addon-language.js',import.meta.url),'utf8'),context);
 const controller=context.window.atlasLanguage;
 assert.equal(controller.current(),language.code);
 assert.equal(picker.firstChild.value,language.code);
 assert.equal(picker.firstChild.childNodes.length,inventory.languages.length);
 if(['nah','sa','und-IN'].includes(language.code)){
  assert.equal(controller.text('journal','English fallback'),'English fallback');
 } else if(!['en','es'].includes(language.code)){
  assert.ok(controller.text('journal'),'Translated navigation missing: '+language.code);
  if(['ar','fa','he'].includes(language.code))assert.equal(nav.firstChild.dir,'rtl');
 }
 assert.doesNotThrow(()=>new Intl.NumberFormat(controller.numberLocale()).format(1234.5));
 assert.equal(controller.base(),language.code==='es'?'es':'en','Untranslated medical content must use the English base');
}
console.log('PASS navigation: all 17 preserved/requested choices, provisional labels, explicit fallbacks, RTL label direction and number locales');
