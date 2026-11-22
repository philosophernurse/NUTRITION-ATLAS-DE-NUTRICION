'use strict';
(()=>{
let schema=null,language='en';
const byId=id=>document.getElementById(id);
const text=(en,es)=>language==='es'?es:en;
const node=(tag,value,cls)=>{const n=document.createElement(tag);if(value!==undefined)n.textContent=value;if(cls)n.className=cls;return n;};
function translate(){document.documentElement.lang=language;document.querySelectorAll('[data-en][data-es]').forEach(n=>n.textContent=n.dataset[language]);byId('schemaLanguage').textContent=language==='en'?'ES':'EN';render();}
function render(){
 if(!schema)return;
 const needle=byId('entitySearch').value.trim().toLocaleLowerCase();const list=byId('entityList');list.replaceChildren();let count=0;
 for(const e of schema.entities){if(needle&&!JSON.stringify(e).toLocaleLowerCase().includes(needle))continue;count++;const details=node('details',undefined,'entity');const summary=node('summary',e.id+' · '+e.name);summary.append(node('span',e.fields.length+' '+text('fields','campos')));details.append(summary,node('p','nutrition_research.'+e.table+' · '+e.table+'_read','muted'));
 const wrap=node('div',undefined,'table-wrap');const table=node('table');const header=node('tr');for(const title of [text('Field','Campo'),text('Type','Tipo'),text('Nullable','Admite nulo'),text('Key','Clave'),text('Stored / derived','Almacenado / derivado'),text('Definition · EN/ES','Definición · EN/ES')])header.append(node('th',title));const thead=node('thead');thead.append(header);table.append(thead);const tbody=node('tbody');for(const f of e.fields){const row=node('tr');for(const value of [f.name,f.type,f.nullable?text('Yes','Sí'):text('No','No'),f.key,f.storage,f.definition])row.append(node('td',value));tbody.append(row);}table.append(tbody);wrap.append(table);details.append(wrap);list.append(details);
 }
 byId('schemaStatus').textContent=count+' / 41 '+text('entities shown','entidades mostradas');byId('schemaVerified').textContent=text('Production structure verified: ','Estructura de producción verificada: ')+schema.implementation.verified_at_utc+' · '+text('Static audit snapshot; no participant data displayed.','Instantánea estática de auditoría; no se muestran datos de participantes.');
 const rules=byId('schemaRuleList');rules.replaceChildren();for(const r of schema.rules){if(needle&&!JSON.stringify(r).toLocaleLowerCase().includes(needle))continue;const card=node('article',undefined,'record');card.append(node('strong',r.id),node('p',r.check),node('small',text('Runtime/release acceptance remains gated. When: ','Aceptación de ejecución/publicación bloqueada. Momento: ')+r.when));rules.append(card);}
 const fixtures=byId('schemaFixtureList');fixtures.replaceChildren();for(const f of schema.fixtures){if(needle&&!JSON.stringify(f).toLocaleLowerCase().includes(needle))continue;const card=node('article',undefined,'record');card.append(node('strong',f.id+' · '+text('not run','sin ejecutar')),node('p',f.definition),node('small',f.rule_ids));fixtures.append(card);}
}
byId('schemaLanguage').addEventListener('click',()=>{language=language==='en'?'es':'en';translate();});byId('entitySearch').addEventListener('input',render);
fetch('/static/research-schema.json',{credentials:'same-origin'}).then(r=>{if(!r.ok)throw Error('HTTP '+r.status);return r.json();}).then(d=>{schema=d;translate();}).catch(e=>{byId('schemaStatus').textContent=text('Schema could not be loaded: ','No se pudo cargar el esquema: ')+e.message;});
})();
