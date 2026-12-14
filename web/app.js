/* No third-party scripts, no localStorage for credentials or clinical records. */
'use strict';
const state = {lang:window.atlasLanguage?.base() ?? 'en', csrf:null, user:null, snapshot:null, activeTab:'foods'};
const tr = {
 en: {
  subbrand:'Research platform · EN/ES',noticeTitle:'Research-only environment',noticeText:'Not validated for clinical decisions. Patient records and medical advice are disabled. USDA values require verified per-food source checks.',eyebrow:'Evidence-centered nutrition research',mainHeading:'Food data with provenance.',mainSub:'Decisions with limits.',mainDescription:'USDA records, immutable source snapshots, and a bilingual research ledger. Unknown values stay unknown.',signinTitle:'Optional account sign-in',signinText:'Create an account to keep your journal across browsers, or use all tools as a guest.',emailLabel:'Email',passwordLabel:'Password',codeLabel:'Authenticator code',loginBtn:'Sign in securely',logoutBtn:'Sign out',tabFoods:'USDA Food Explorer',tabJournal:'Food Journal',tabEvidence:'Evidence Ledger',tabConditions:'Condition Contexts',tabGovernance:'Governance',foodsTitle:'Search FoodData Central',foodsHelp:'Queries are sent to USDA from our protected server. Search results need the exact source record before nutrient use.',searchBtn:'Search',detailTitle:'Food detail',selectFood:'Sync & select',loading:'Loading…',emptyDetail:'Select a USDA record to inspect nutrients and its source fingerprint.',journalTitle:'Journal & portions',intakeEnergyTitle:'Daily caloric intake',journalHint:'Entries belong to your account. Arithmetic uses fixed source snapshots; missing values stay unknown.',snapshotLabel:'Selected snapshot',gramsLabel:'Portion in grams',dateLabel:'Date consumed',saveEntry:'Record portion',summaryTitle:'Daily nutrient coverage',refreshSummary:'Refresh',thNutrient:'Nutrient',thTotal:'Measured total',thCoverage:'Coverage',evidenceTitle:'Evidence ledger',evidenceIntro:'Research summaries imported from the archive; not independently validated for clinical use.',conditionsTitle:'Condition research contexts',conditionIntro:'Education only. No individualized medical prescriptions or cancer treatment claims.',governanceTitle:'Version and release status',footerText:'MOHIM Research · Education and software development only',signedIn:'Signed in as',noEntries:'No entries for this day. An empty journal does not establish zero intake.',partial:'Partial coverage: at least one logged food lacks this nutrient value.',complete:'Complete across logged foods',notReviewed:'Not clinically reviewed',pending:'Pending verification',source:'Source record',archiveFoodTitle:'Archive names · unverified FDC IDs',recorded:'Portion recorded',none:'No records available',requireSelection:'Sync and select a food in the Explorer first.',invalid:'Request could not be completed',newSource:'A new immutable source snapshot was stored.',unchangedSource:'The source payload is unchanged; using existing snapshot.'
 },
 es: {
  subbrand:'Plataforma de investigación · EN/ES',noticeTitle:'Entorno exclusivo de investigación',noticeText:'No validado para decisiones clínicas. Los expedientes de pacientes y los consejos médicos están deshabilitados. Los valores del USDA requieren verificación por alimento.',eyebrow:'Investigación nutricional centrada en evidencia',mainHeading:'Datos alimentarios con procedencia.',mainSub:'Decisiones con límites.',mainDescription:'Registros del USDA, versiones inmutables y evidencia bilingüe. Los valores desconocidos permanecen desconocidos.',signinTitle:'Acceso seguro para investigación',signinText:'Cree una cuenta para conservar su diario entre navegadores o use todas las herramientas como visitante.',emailLabel:'Correo electrónico',passwordLabel:'Contraseña',codeLabel:'Código autenticador',loginBtn:'Iniciar sesión',logoutBtn:'Cerrar sesión',tabFoods:'Explorar alimentos USDA',tabJournal:'Diario de alimentos',tabEvidence:'Registro de evidencia',tabConditions:'Contextos clínicos',tabGovernance:'Gobernanza',foodsTitle:'Buscar en FoodData Central',foodsHelp:'La búsqueda se envía al USDA desde el servidor protegido. Antes de usar nutrientes es necesario sincronizar el registro exacto.',searchBtn:'Buscar',detailTitle:'Detalle del alimento',selectFood:'Sincronizar y elegir',loading:'Cargando…',emptyDetail:'Elija un registro del USDA para revisar nutrientes y huella de procedencia.',journalTitle:'Diario y porciones',intakeEnergyTitle:'Ingesta calórica diaria',journalHint:'Los registros pertenecen a su cuenta. Los cálculos usan fuentes fijas; lo desconocido sigue siendo desconocido.',snapshotLabel:'Registro seleccionado',gramsLabel:'Porción en gramos',dateLabel:'Fecha de consumo',saveEntry:'Registrar porción',summaryTitle:'Cobertura nutricional diaria',refreshSummary:'Actualizar',thNutrient:'Nutriente',thTotal:'Total medido',thCoverage:'Cobertura',evidenceTitle:'Registro de evidencia',evidenceIntro:'Resúmenes de investigación importados; no cuentan con validación clínica independiente.',conditionsTitle:'Contextos de investigación',conditionIntro:'Solo educación. Sin prescripción individual ni afirmaciones de curación del cáncer.',governanceTitle:'Versión y requisitos de publicación',footerText:'MOHIM Investigación · Solo educación y desarrollo de software',signedIn:'Sesión iniciada:',noEntries:'No existen entradas para este día. Un diario vacío no equivale a ingesta cero.',partial:'Cobertura parcial: falta este nutriente en al menos un alimento registrado.',complete:'Completo para los alimentos anotados',notReviewed:'Sin revisión clínica',pending:'Verificación pendiente',source:'Registro de origen',archiveFoodTitle:'Nombres del archivo · IDs sin verificar',recorded:'Porción registrada',none:'No hay registros disponibles',requireSelection:'Primero sincronice y seleccione un alimento en el explorador.',invalid:'No se pudo completar la solicitud',newSource:'Se creó una versión inmutable del origen.',unchangedSource:'La fuente no cambió; se conserva la versión existente.'
 }
};
const $ = id => document.getElementById(id);
function t(key){return window.atlasLanguage?.text(key, tr[state.lang][key]) || tr[state.lang][key] || key;}
function node(tag,text,cl=''){const x=document.createElement(tag);if(text!==undefined&&text!==null)x.textContent=String(text);if(cl)x.className=cl;return x;}
function show(id,visible){$(id).classList.toggle('hidden',!visible);}
function translated(obj){if(obj&&typeof obj==='object'&&!Array.isArray(obj))return obj[state.lang]??obj.en??JSON.stringify(obj);return String(obj??'');}
function setStatus(id,txt){$(id).textContent=txt||'';}
async function api(path,opts={}){
 if (state.user?.guest && path.startsWith('/api/intake')) return window.atlasGuestJournal.request(path,opts);
 const headers = {'Accept':'application/json',...(opts.body?{'Content-Type':'application/json'}:{}),...(opts.headers||{})};
 if(opts.method && opts.method!=='GET' && state.csrf)headers['X-CSRF-Token']=state.csrf;
 let res;
 try{res=await fetch(path,{credentials:'same-origin',...opts,headers});}catch(e){throw new Error('Network unavailable / Red no disponible');}
 let body;try{body=await res.json();}catch(e){body={detail:`HTTP ${res.status}`};}
 if (!res.ok) {
  const error = new Error(typeof body.detail === 'string' ? body.detail : `HTTP ${res.status}`);
  error.status = res.status;
  throw error;
 }
 return body;
}
function paintLanguage(){
 const labels=['subbrand','noticeTitle','noticeText','eyebrow','mainDescription','signinTitle','signinText','emailLabel','passwordLabel','codeLabel','logoutBtn','tabFoods','tabJournal','tabEvidence','tabConditions','tabGovernance','foodsTitle','foodsHelp','searchBtn','detailTitle','journalTitle','intakeEnergyTitle','journalHint','snapshotLabel','gramsLabel','dateLabel','saveEntry','summaryTitle','refreshSummary','thNutrient','thTotal','thCoverage','evidenceTitle','evidenceIntro','conditionsTitle','conditionIntro','governanceTitle','footerText','archiveFoodTitle'];
 for (const key of labels) {
  const label = $(key);
  if (label) label.textContent = t(key);
 }
 $('mainHeading').replaceChildren(document.createTextNode(t('mainHeading')),node('br'),node('em',t('mainSub')));
 $('loginBtn').replaceChildren(document.createTextNode(t('loginBtn')+' '),node('span','→'));
 const spanish = state.lang === 'es';
 $('query').placeholder = spanish ? 'p. ej., repollo crudo, champiñones, avena' : 'e.g., cabbage raw, mushrooms, oats';
 $('snapshotInfo').placeholder = spanish ? 'Primero sincronice un alimento en el explorador' : 'Sync a food in the Explorer first';
 const groceryChecklist = $('researchFoodChecklist');
 if (groceryChecklist) {
   groceryChecklist.hash = spanish ? 'lista-de-compras' : 'grocery-list';
 }
 document.documentElement.lang=state.lang;
 if(!state.snapshot)$('foodDetail').textContent=t('emptyDetail');
 if (state.user) $('welcomeText').textContent = state.user.guest ? (state.lang === 'es' ? 'Visitante' : 'Guest') : t('signedIn') + ' ' + state.user.email;
}
function authenticated(user) {
 user.guest = user.guest || user.email.endsWith('@guest.nourish.invalid');
 state.user = user;
 state.csrf = user.csrf;
 show('loginPanel', user.guest);
 show('workspace', true);
 show('logoutBtn', true);
 $('welcomeText').textContent = user.guest ? (state.lang === 'es' ? 'Visitante' : 'Guest') : t('signedIn') + ' ' + user.email;
 $('roleTag').textContent = user.guest ? (state.lang === 'es' ? 'Acceso público' : 'Public access') : user.role;
 $('securityCenter')?.classList.toggle('hidden', user.guest);
 showTab(state.activeTab);
}
async function unauthenticated() {
 state.user = null;
 state.csrf = null;
 state.snapshot = null;
 show('loginPanel', true);
 show('workspace', false);
 show('logoutBtn', false);
 try {
  const openGuest = async () => {
   const user = await api('/api/auth/me').catch(() => api('/api/public/guest', {method: 'POST'}));
   authenticated(user);
  };
  if (navigator.locks) await navigator.locks.request('nourish-atlas-guest', openGuest);
  else await openGuest();
 } catch (error) {
  setStatus('loginStatus', error.message);
 }
}
async function login(e){e.preventDefault();setStatus('loginStatus',t('loading'));$('loginBtn').disabled=true;try{let user=await api('/api/auth/login',{method:'POST',body:JSON.stringify({email:$('email').value,password:$('password').value,otp:$('otp').value})});authenticated(user);$('password').value='';$('otp').value='';await showTab('foods');}catch(e){setStatus('loginStatus',e.message);}finally{$('loginBtn').disabled=false;if(state.user && !state.user.guest)setStatus('loginStatus','');}}
async function logout(){try{await api('/api/auth/logout',{method:'POST'});}finally{unauthenticated();}}
function switchTab(tab){state.activeTab=tab;for(const b of document.querySelectorAll('.tabs button'))b.classList.toggle('selected',b.dataset.tab===tab);for(const el of document.querySelectorAll('.view'))el.classList.toggle('hidden',el.id!==`view-${tab}`);}
async function showTab(tab){switchTab(tab);try{if(tab==='foods')await loadAliases();if(tab==='journal')await loadSummary();if(tab==='evidence')await loadEvidence();if(tab==='conditions')await loadConditions();if(tab==='governance')await loadGovernance();}catch(e){const dest={journal:'journalStatus',evidence:'evidenceList',conditions:'conditionList',governance:'governanceInfo'}[tab];if(dest)setStatus(dest,e.message);}}
async function loadAliases(){
 const rows=await api('/api/reference/foods');const root=$('archiveFoodList');root.replaceChildren();
 for(const f of rows){const b=node('button',translated(f.name));b.title=t('pending')+' · FDC '+(f.expected_fdc_id??'unknown');b.type='button';b.addEventListener('click',()=>{$('query').value=translated(f.name).replace(/,.*$/, '');$('query').focus();});root.append(b);}
}
async function search(event) {
 event.preventDefault();
 const query = $('query').value.trim();
 if (query.length < 2) return;

 const results = $('searchResults');
 const button = $('searchBtn');
 results.replaceChildren();
 setStatus('searchStatus', t('loading'));
 button.disabled = true;
 try {
  const response = await api(`/api/foods/search?q=${encodeURIComponent(query)}`);
  for (const food of response.results) {
   const item = node('article', null, 'food-result');
   const description = node('div');
   const sourceName = node('strong', food.description);
   description.append(sourceName, node('small', `${food.data_type} · FDC ${food.fdc_id}`));
   const select = node('button', t('selectFood'));
   select.dataset.atlasCopy = 'selectFood';
   select.type = 'button';
   select.addEventListener('click', () => sync(food.fdc_id, select));
   item.append(description, select);
   results.append(item);
  }
  setStatus('searchStatus', `${response.record_count} · USDA`);
 } catch (error) {
  const messages = {
   401: {en: 'Sign in again to search inside the Atlas, or use the USDA website below.', es: 'Vuelva a iniciar sesión para buscar en el Atlas o use el sitio web del USDA.'},
   429: {en: 'Too many requests. Try again in a few minutes, or use the USDA website below.', es: 'Hay demasiadas solicitudes. Intente de nuevo en unos minutos o use el sitio web del USDA.'}
  };
  const fallback = {en: 'The Atlas could not load USDA results. Try again, or use the USDA website below.', es: 'El Atlas no pudo cargar los resultados del USDA. Intente de nuevo o use el sitio web del USDA.'};
  const key = error.status === 401 ? 'searchSignIn' : error.status === 429 ? 'searchLimit' : 'searchError';
  setStatus('searchStatus', window.atlasLanguage?.text(key, translated(messages[error.status] ?? fallback)) ?? translated(fallback));
 } finally {
  button.disabled = false;
 }
}
let foodSelectionRequest = 0;
async function sync(fdc, button) {
 const selectionRequest = ++foodSelectionRequest;
 button.disabled = true;
 button.textContent = t('loading');
 try {
  const result = await api(`/api/foods/${fdc}/sync`, {method: 'POST'});
  const data = await api(`/api/foods/${fdc}`);
  if (selectionRequest !== foodSelectionRequest || !state.user || !$('snapshotInfo')) return;
  if (result.snapshot_id !== data.snapshot_id) {
   throw new Error(state.lang === 'es' ? 'El registro de origen cambió. Vuelva a seleccionar el alimento.' : 'The source record changed. Select the food again.');
  }
  drawFood(data);
  window.atlasGuestJournal.select(data);
  state.snapshot = data.snapshot_id;
  $('snapshotInfo').value = `${data.description} · #${data.snapshot_id}`;
  $('recordSelectedFood').hidden = false;
  const photoLink = $('photoSelectedFood');
  photoLink.href = '/static/photo-diary.html?fdc=' + encodeURIComponent(data.fdc_id);
  photoLink.hidden = false;
  window.atlasLanguage?.refreshLinks();
  setStatus('searchStatus', result.status === 'new' ? t('newSource') : t('unchangedSource'));
 } catch (error) {
  if (selectionRequest === foodSelectionRequest && $('searchStatus')) setStatus('searchStatus', error.message);
 } finally {
  button.disabled = false;
  button.textContent = t('selectFood');
 }
}
function drawFood(f){const root=$('foodDetail');root.replaceChildren();root.append(node('h3',f.description));const tags=node('div',null,'meta-grid');for(const label of [`FDC ${f.fdc_id}`,f.data_type,`#${f.snapshot_id}`,f.publication_date||'date unknown'])tags.append(node('span',label));root.append(tags,node('p',t('source')+': USDA FDC · 100g','muted'),node('p',`SHA-256 ${f.payload_sha256}`,'source-hash'));
 const wrap=node('div',null,'scroll-area');const table=node('table',null,'data-table');const head=node('thead');const hrow=node('tr');for(const h of [t('thNutrient'),t('thTotal')+' / 100 g'])hrow.append(node('th',h));head.append(hrow);table.append(head);const body=node('tbody');for(const n of f.nutrients){const row=node('tr');row.append(node('td',n.name),node('td',`${Number(n.amount_per_100g).toLocaleString(window.atlasLanguage?.numberLocale() ?? state.lang)} ${n.unit}`));body.append(row);}table.append(body);wrap.append(table);root.append(wrap);}
async function addEntry(event) {
 event.preventDefault();
 const button = $('saveEntry');
 if (button.disabled) return;
 if (!state.snapshot) {
  setStatus('journalStatus', t('requireSelection'));
  return;
 }
 const grams = $('grams').value;
 const eatenOn = $('day').value;
 button.disabled = true;
 setStatus('journalStatus', t('loading'));
 try {
  await api('/api/intake', {method: 'POST', body: JSON.stringify({
   snapshot_id: state.snapshot, grams, eaten_on: eatenOn
  })});
  if (!$('journalStatus')) return;
  if ($('grams').value === grams) $('grams').value = '';
  setStatus('journalStatus', t('recorded'));
  await loadSummary();
 } catch (error) {
  if ($('journalStatus')) setStatus('journalStatus', error.message);
 } finally {
  button.disabled = false;
 }
}
function renderIntakeEnergy(energy) {
 const spanish = state.lang === 'es';
 const value = $('intakeEnergyValue');
 const coverage = $('intakeEnergyCoverage');
 value.textContent = '— kcal';
 if (!energy) {
  coverage.textContent = spanish ? 'No se pudo cargar el total de calorías.' : 'Could not load the calorie total.';
 } else if (energy.entry_count === 0) {
  coverage.textContent = spanish ? 'No hay alimentos registrados para esta fecha.' : 'No foods logged for this date.';
 } else if (energy.measured_kcal === null) {
  coverage.textContent = spanish ? 'Los alimentos registrados no tienen un valor de energía disponible.' : 'Energy values are unavailable for the logged foods.';
 } else {
  const total = Number(energy.measured_kcal);
  const formatted = new Intl.NumberFormat(window.atlasLanguage?.numberLocale() ?? state.lang, {maximumFractionDigits: 4}).format(total);
  value.textContent = total > 0 && total < 0.0001 ? '< 0.0001 kcal' : formatted + ' kcal';
  const counts = energy.covered_entries + ' / ' + energy.entry_count;
  coverage.textContent = energy.missing_entries > 0
   ? (spanish ? 'Total parcial · Registros con energía: ' : 'Partial total · Entries with energy values: ') + counts
   : (spanish ? 'Energía disponible para todos los registros: ' : 'Energy available for all entries: ') + counts;
 }
}

let summaryRequestId = 0;
async function loadSummary() {
 const requestId = ++summaryRequestId;
 const day = $('day').value;
 $('intakeEnergyValue').textContent = '— kcal';
 $('intakeEnergyCoverage').textContent = day ? t('loading') : '';
 $('summaryMeta').textContent = '';
 $('nutrientBody').replaceChildren();
 $('entryList').replaceChildren();
 if (!day || !state.user) return;
 const query = '?day=' + encodeURIComponent(day);
 try {
  const [summary, entries, energy] = await Promise.all([
   api('/api/intake/summary' + query),
   api('/api/intake' + query),
   api('/api/intake/energy' + query).catch(() => null)
  ]);
  if (requestId !== summaryRequestId || $('day').value !== day || !state.user || !$('intakeEnergyValue')) return;
  renderIntakeEnergy(energy);
  $('summaryMeta').textContent = summary.entry_count === 0 ? t('noEntries') : `${summary.entry_count} · ${summary.status === 'partial' ? t('partial') : t('complete')}`;
  const root = $('nutrientBody');
  for (const n of summary.nutrients) {
   const row = node('tr');
   row.append(node('td', n.name), node('td', `${n.measured_total == null ? '—' : Number(n.measured_total).toLocaleString(window.atlasLanguage?.numberLocale() ?? state.lang, {maximumFractionDigits: 4})} ${n.unit}`),
    node('td', n.coverage === 'partial' ? `${t('partial')} (${n.missing_entries})` : t('complete')));
   root.append(row);
  }
  const list = $('entryList');
  for (const e of entries) {
   const item = node('article', null, 'record-card');
   item.append(node('p', `${e.description} · ${Number(e.grams).toLocaleString(window.atlasLanguage?.numberLocale() ?? state.lang)} g · ${new Intl.DateTimeFormat(window.atlasLanguage?.numberLocale() ?? state.lang).format(new Date(e.day + 'T12:00:00'))}`));
   const source = node('a', `USDA FDC ${e.fdc_id} · #${e.snapshot_id}`);
   source.href = 'https://fdc.nal.usda.gov/food-details/' + encodeURIComponent(e.fdc_id) + '/nutrients';
   source.target = '_blank'; source.rel = 'noopener noreferrer'; item.append(source);
   if (e.payload_sha256) item.append(node('p', 'SHA-256 ' + e.payload_sha256, 'source-hash'));
   list.append(item);
  }
 } catch (error) {
  if (requestId !== summaryRequestId || !$('intakeEnergyValue') || !state.user) return;
  renderIntakeEnergy(null);
  $('summaryMeta').textContent = error.message;
 }
}
function researchCard(title,body,meta,sourceURL,citation='',recordId=''){const card=node('article',null,'record-card');card.append(node('strong',title),node('p',body),node('small',meta));const foot=node('div',null,'cite-row');if(typeof sourceURL==='string'&&/^https:\/\/[^\s]+$/.test(sourceURL)){const label=sourceURL.includes('doi.org/')?'DOI ↗':sourceURL.includes('pubmed.ncbi.nlm.nih.gov/')?'PubMed ↗':sourceURL.includes('indico.dkfz.de/')?'Abstract ↗':'Source ↗';const a=node('a',label,'micro-cite');a.href=sourceURL;a.target='_blank';a.rel='noopener noreferrer';a.setAttribute('aria-label',label+' '+title);foot.append(a);}if(recordId)foot.append(node('span',recordId,'cite-id'));if(foot.childNodes.length)card.append(foot);if(citation){const detail=node('details',null,'citation-detail');detail.append(node('summary',state.lang==='es'?'Cita completa':'Full citation'),node('p',citation));card.append(detail);}return card;}
const researchFoodEvidence = [
  {
    id: 'BCFOOD-PREDIMED',
    topic: {en: 'Mediterranean diet, olive oil and nuts', es: 'Dieta mediterránea, aceite de oliva y frutos secos'},
    claim: {
      en: 'In the corrected PREDIMED analysis, 35 first invasive breast cancers occurred among 4,152 women. The adjusted hazard ratio was 0.31 (95% CI 0.13–0.77) for the Mediterranean diet with extra-virgin olive oil and 0.53 (0.23–1.26) for the diet with mixed nuts (walnuts, hazelnuts and almonds), versus advice to reduce dietary fat. Few events and the combined diet intervention limit interpretation. This was a prevention outcome.',
      es: 'En el análisis corregido de PREDIMED, se registraron 35 primeros casos de cáncer de mama invasivo entre 4.152 mujeres. La razón de riesgos instantáneos ajustada fue de 0,31 (IC del 95 % 0,13–0,77) con la dieta mediterránea y aceite de oliva virgen extra y de 0,53 (0,23–1,26) con la dieta y frutos secos variados (nueces, avellanas y almendras), frente al consejo de reducir la grasa. El bajo número de casos y la intervención combinada limitan la interpretación. El desenlace fue de prevención.',
    },
    state: {en: 'Prespecified secondary outcome · corrected trial analysis', es: 'Desenlace secundario preespecificado · análisis corregido'},
    source_url: 'https://doi.org/10.1001/jamainternmed.2015.4838',
    citation: 'Toledo et al. JAMA Intern Med. 2015;175:1752–1760. doi:10.1001/jamainternmed.2015.4838. Correction: doi:10.1001/jamainternmed.2018.6460.',
  },
  {
    id: 'BCFOOD-SOY',
    topic: {en: 'Soy foods after breast cancer diagnosis', es: 'Alimentos de soya después del diagnóstico de cáncer de mama'},
    claim: {
      en: 'In pooled cohorts, higher soy intake after diagnosis was associated with lower recurrence. Tofu, edamame and soy milk are lookup examples. The study estimated overall intake and cannot establish a treatment effect for any individual food.',
      es: 'En un análisis conjunto de cohortes, un mayor consumo de soya después del diagnóstico se asoció con menor recurrencia. Tofu, edamame y bebida de soya son ejemplos para la búsqueda. El estudio estimó el consumo total y no permite establecer un efecto terapéutico de un alimento individual.',
    },
    state: {en: 'Observational · recurrence', es: 'Observacional · recurrencia'},
    source_url: 'https://pubmed.ncbi.nlm.nih.gov/22648714/',
    citation: 'Nechuta et al. Am J Clin Nutr. 2012;96:123–132. PMID 22648714.',
  },
  {
    id: 'BCFOOD-YOGURT',
    topic: {en: 'Tested yogurt and natural killer cell activity', es: 'Yogur estudiado y actividad de células NK'},
    claim: {
      en: 'A 12-week study in older adults compared a specific drinkable yogurt with milk and measured natural killer cell activity. Generic yogurt searches are for nutrient composition. The study did not assess breast cancer outcomes.',
      es: 'Un estudio de 12 semanas en adultos mayores comparó un yogur bebible específico con leche y midió la actividad de las células NK. Las búsquedas de yogur genérico sirven para consultar la composición nutricional. El estudio no evaluó desenlaces del cáncer de mama.',
    },
    state: {en: 'Clinical trial · immune marker', es: 'Ensayo clínico · marcador inmunitario'},
    source_url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC5490537/',
    citation: 'Immunity and yogurt intervention study. PMCID PMC5490537.',
  },
  {
    id: 'BCFOOD-FERMENTED',
    topic: {en: 'Fermented foods and the microbiome', es: 'Alimentos fermentados y microbioma'},
    claim: {
      en: 'A feeding study of a fermented-food diet, with foods such as kefir and fermented vegetables, found greater microbiome diversity and changes in inflammatory markers. The study did not measure breast cancer incidence or recurrence.',
      es: 'Un estudio de alimentación con productos fermentados, como kéfir y verduras fermentadas, encontró mayor diversidad del microbioma y cambios en marcadores inflamatorios. El estudio no midió la incidencia ni la recurrencia del cáncer de mama.',
    },
    state: {en: 'Feeding trial · microbiome and inflammatory markers', es: 'Ensayo de alimentación · microbioma y marcadores inflamatorios'},
    source_url: 'https://pubmed.ncbi.nlm.nih.gov/34256014/',
    citation: 'Wastyk et al. Cell. 2021;184:4137–4153.e14. PMID 34256014.',
  },
  {
    id: 'BCFOOD-SHIITAKE',
    topic: {en: 'Dried shiitake and immune markers', es: 'Shiitake seco y marcadores inmunitarios'},
    claim: {
      en: 'A four-week study in healthy younger adults compared two amounts of dried shiitake and measured immune markers. Both groups received shiitake. Breast cancer outcomes and effects of fresh shiitake were outside the study scope.',
      es: 'Un estudio de cuatro semanas en adultos jóvenes sanos comparó dos cantidades de shiitake seco y midió marcadores inmunitarios. Ambos grupos recibieron shiitake. El estudio no evaluó desenlaces del cáncer de mama ni los efectos del shiitake fresco.',
    },
    state: {en: 'Two-dose intervention · immune markers', es: 'Intervención con dos dosis · marcadores inmunitarios'},
    source_url: 'https://pubmed.ncbi.nlm.nih.gov/25866155/',
    citation: 'Dai et al. J Am Coll Nutr. 2015;34:478–487. PMID 25866155.',
  },
  {
    id: 'INFL-AICR-2026',
    topic: {en: 'Anti-inflammatory eating pattern (AICR dietitian guidance)', es: 'Patrón de alimentación antiinflamatorio (guía de dietistas de AICR)'},
    claim: {
      en: 'AICR dietitians describe an overall plant-rich pattern: vegetables, fruit, legumes, whole grains, nuts and seeds, fatty fish, extra-virgin olive oil, herbs and spices, coffee and tea. They advise limiting sugary drinks, refined grains, fast food, processed meat and alcohol. This is a consumer article built on dietitian interviews; it cites no individual studies and does not grade evidence. It notes that research on whole dietary patterns is stronger than research on single foods or nutrients.',
      es: 'Dietistas de AICR describen un patrón general rico en plantas: verduras, frutas, leguminosas, granos integrales, frutos secos y semillas, pescado graso, aceite de oliva extra virgen, hierbas y especias, café y té. Recomiendan limitar bebidas azucaradas, granos refinados, comida rápida, carnes procesadas y alcohol. Es un artículo de divulgación basado en entrevistas con dietistas; no cita estudios individuales ni gradúa la evidencia. Señala que la investigación sobre patrones alimentarios completos es más sólida que la de alimentos o nutrientes aislados.',
    },
    state: {en: 'Secondary guidance · organization blog, not primary evidence', es: 'Guía secundaria · blog institucional, no evidencia primaria'},
    source_url: 'https://www.aicr.org/resources/blog/anti-inflammatory-foods-what-dietitians-recommend/',
    citation: 'Rosenbloom, C. (2026, November 16). Anti-inflammatory foods: What dietitians recommend. American Institute for Cancer Research.',
  },
];

async function loadEvidence(){
  const archive = await api('/api/evidence');
  const root = $('evidenceList');
  root.replaceChildren();
  const filter = $('evidenceGroup')?.value || 'all';
  const needle = ($('evidenceQuery')?.value || '').trim().toLocaleLowerCase();
  const archiveIds = new Set(archive.map(record => record.id));
  const rows = [...archive, ...researchFoodEvidence.filter(record => !archiveIds.has(record.id))];
  for (const record of rows) {
    const id = String(record.id || '');
    const exercise = id.startsWith('EXON-');
    if ((filter === 'exon' && !exercise) ||
        (filter === 'other' && exercise) ||
        (filter === 'breast-foods' && !id.startsWith('BCFOOD-'))) continue;
    const title = translated(record.topic);
    const claim = translated(record.claim);
    const status = translated(record.state);
    const combined = [id, title, claim, status, record.citation].join(' ').toLocaleLowerCase();
    if (needle && !combined.includes(needle)) continue;
    const provenance = window.atlasEvidenceProvenance(record);
    const missingSource = state.lang === 'es'
      ? 'Afirmación retenida: faltan una URL HTTPS y/o una cita. El archivo original se conserva para revisión.'
      : 'Claim withheld: an HTTPS source URL and/or citation is missing. The original archive is preserved for review.';
    const sourceStatus = provenance === 'missing'
      ? (state.lang === 'es' ? 'Procedencia incompleta' : 'Incomplete provenance')
      : (state.lang === 'es' ? 'Fuente proporcionada; sin verificación independiente' : 'Source supplied; not independently verified');
    root.append(researchCard(title, provenance === 'missing' ? missingSource : claim,
      `${status} · ${sourceStatus} · ${t('notReviewed')}`,
      provenance === 'missing' ? null : record.source_url, record.citation, id));
  }
  if (!root.childNodes.length) root.textContent = t('none');
}
async function loadConditions(){const rows=await api('/api/conditions');const root=$('conditionList');root.replaceChildren();for(const r of rows){root.append(researchCard(translated(r.label),translated(r.priorities),`${t('notReviewed')} · ${translated(r.guardrail)}`));}if(!rows.length)root.textContent=t('none');}
async function loadGovernance(){const r=await api('/api/governance');const root=$('governanceInfo');root.replaceChildren();root.append(researchCard('Clinical validation / Validación clínica',r.clinical_validation?'Yes':'Not validated',r.patient_data_enabled?'Patient data enabled':'Patient records disabled'));root.append(researchCard('Canonical 41-entity contract / Contrato de 41 entidades',r.canonical_41_entity_schema,'v0.3.3'));root.append(researchCard('Proposed module / Módulo propuesto',r.v0_3_4,'v0.3.4'));for(const c of r.contracts)root.append(researchCard(c.version,c.status,JSON.stringify(c.decision_state)));}
document.addEventListener('atlas-language-change', async () => {
 state.lang = window.atlasLanguage.base();
 paintLanguage();
 if (state.user) await showTab(state.activeTab);
});
$('loginForm').addEventListener('submit',login);$('logoutBtn').addEventListener('click',logout);$('searchForm').addEventListener('submit',search);$('intakeForm').addEventListener('submit',addEntry);$('refreshSummary').addEventListener('click',loadSummary);$('day').addEventListener('change',loadSummary);document.querySelectorAll('.tabs button').forEach(b=>b.addEventListener('click',()=>showTab(b.dataset.tab)));
const now = new Date();
const month = String(now.getMonth() + 1).padStart(2, '0');
const dayOfMonth = String(now.getDate()).padStart(2, '0');
$('day').value = `${now.getFullYear()}-${month}-${dayOfMonth}`;
paintLanguage();
api('/api/auth/me').then(authenticated).catch(unauthenticated);
// Search within the research evidence catalogue; network requests stay authenticated.
$('evidenceQuery')?.addEventListener('input',()=>{if(state.user&&state.activeTab==='evidence')loadEvidence().catch(e=>setStatus('evidenceList',e.message));});
$('evidenceGroup')?.addEventListener('change',()=>{if(state.user&&state.activeTab==='evidence')loadEvidence().catch(e=>setStatus('evidenceList',e.message));});


$('researchFoodShortcuts')?.addEventListener('click', event => {
  const food = event.target.closest('button[data-food-query]');
  if (!food || $('searchBtn').disabled) return;
  $('query').value = food.dataset.foodQuery;
  $('query').focus();
  $('searchForm').requestSubmit();
});

// Nutrient gaps and similar foods (adapted from Nutri-ATLAS); kept in its own file.
document.head.append(Object.assign(document.createElement('script'), {src: '/static/nutrient-guidance.js?v=1', defer: true}));
