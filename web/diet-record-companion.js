/* Nourish Atlas · Diet Record Companion.
   Adapted from the "Diet & Wellness PLUS — Private Offline Edition" package (app 2.0.0-review).
   Ships with an EMPTY record: no participant data, intake values or narrative-specific findings.
   Entries are kept only in this browser's localStorage; nothing is sent to the Atlas server.
   No inline scripts or style attributes (CSP: script-src 'self'; style-src 'self'). */
'use strict';
(() => {
  const STORAGE_KEY = 'nourish-atlas.diet-record-companion.v1';
  const SNAPSHOT_KEY = 'nourish-atlas.diet-record-companion.snapshots.v1';
  const APP_VERSION = '1.0.0-candidate';
  const SCHEMA_VERSION = 'nourish-diet-record-companion-1.0-provisional';

  const deepClone = value => JSON.parse(JSON.stringify(value));
  const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const num = (value, fallback = 0) => {
    if (value === null || value === undefined || value === '') return fallback;
    const n = Number(value);
    return Number.isFinite(n) ? n : fallback;
  };
  const known = value => Number.isFinite(num(value, NaN));
  const round = (value, digits = 1) => {
    const n = Number(value);
    if (!Number.isFinite(n)) return '—';
    return n.toLocaleString('en-US', {maximumFractionDigits: digits, minimumFractionDigits: 0});
  };
  const pct = (actual, reference) => {
    const a = num(actual, NaN), r = num(reference, NaN);
    return Number.isFinite(a) && Number.isFinite(r) && r > 0 ? a / r * 100 : NaN;
  };
  const bi = (en, es) => `<span lang="en">${en}</span><span lang="es" hidden>${es}</span>`;
  const lang = () => (window.atlasLanguage && typeof window.atlasLanguage.base === 'function' ? window.atlasLanguage.base() : 'en');
  const relabel = () => { if (window.atlasLanguage && typeof window.atlasLanguage.refresh === 'function') window.atlasLanguage.refresh(); };
  const $ = id => document.getElementById(id);

  function download(filename, text, type) {
    const blob = new Blob([text], {type});
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url; a.download = filename;
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(() => URL.revokeObjectURL(url), 500);
  }

  /* ---------- Reference sets (adults 31–50; not pregnant or lactating) ----------
     National Academies DRIs as summarized by NIH ODS. Values are editable per row. */
  const REFERENCE_SETS = {
    'adult-male-31-50': {fiber:38, la:17, ala:1.6, thiamin:1.2, riboflavin:1.3, niacin:16, b6:1.3, b12:2.4, folate:400, vitc:90, vitd:15, 'vita-rae':900, vitk:120, vite:15, calcium:1000, iron:8, magnesium:420, potassium:3400, zinc:11, water:3700},
    'adult-female-31-50': {fiber:25, la:12, ala:1.1, thiamin:1.1, riboflavin:1.1, niacin:14, b6:1.3, b12:2.4, folate:400, vitc:75, vitd:15, 'vita-rae':700, vitk:90, vite:15, calcium:1000, iron:18, magnesium:320, potassium:2600, zinc:8, water:2700}
  };
  const REFERENCE_LABELS = {
    'adult-male-31-50': 'Adult male 31–50 DRI',
    'adult-female-31-50': 'Adult female 31–50 DRI (not pregnant/lactating)',
    custom: 'Custom (edited to match report)'
  };

  const nutrientRow = (id, category, name, unit, refType, mode, reference, note, min = null, max = null) =>
    ({id, category, name, actual: null, unit, refType, min, max, mode, reference, note});

  const defaultState = {
    profile: {
      recordLabel: '', recordStart: '', recordEnd: '', age: '', sex: '', heightIn: '', weightLb: '',
      activity: 'Verify', smokingStatus: 'Verify', daysRecorded: 3, referenceSet: 'adult-male-31-50',
      energyTarget: '', reportedEnergy: '', exerciseMinutes: '', exerciseKcalLow: '', exerciseKcalHigh: '', reportSource: ''
    },
    nutrients: [
      nutrientRow('energy','Energy','Energy','kcal','EER estimate','target','EER from your report','Estimated Energy Requirement is model-based; a gap is not proof of a true deficit.'),
      nutrientRow('carb','Macronutrients','Carbohydrate','g','RDA','minimum','National Academies DRI','RDA is a minimum adequacy reference; AMDR (45–65% of energy) is checked separately.',130),
      nutrientRow('fiber','Macronutrients','Dietary fiber','g','AI','minimum','Reference set','AI, not a diagnostic threshold.'),
      nutrientRow('sugar','Macronutrients','Total sugar','g','Context only','context','No total-sugar DRI','Total sugar cannot be judged against an added-sugar limit.'),
      nutrientRow('protein','Macronutrients','Protein','g','RDA','minimum','0.8 g/kg body weight','RDA is not a ceiling. Calculated from the weight in the profile.'),
      nutrientRow('fat','Macronutrients','Total fat','g','AMDR only','context','20–35% of energy','No RDA for total fat; percent of energy is the relevant check.'),
      nutrientRow('satfat','Macronutrients','Saturated fat','g','Policy limit','maximum','<10% of reported energy','Maximum recalculates from reported energy.'),
      nutrientRow('mufa','Macronutrients','Monounsaturated fat','g','Context only','context','No DRI','Interpret within food sources and the whole pattern.'),
      nutrientRow('pufa','Macronutrients','Polyunsaturated fat','g','Context only','context','No total PUFA RDA','Specific essential fatty acids have AIs.'),
      nutrientRow('trans','Macronutrients','Trans fatty acids','g','As low as possible','context','Food-pattern guidance','No DRI target.'),
      nutrientRow('chol','Macronutrients','Cholesterol','mg','Context only','context','No current numeric DRI','The absence of an RDA does not by itself mean “no adjustment.”'),
      nutrientRow('la','Macronutrients','Linoleic acid (18:2)','g','AI','minimum','Reference set','Exceeding an AI does not require reduction.'),
      nutrientRow('ala','Macronutrients','Alpha-linolenic acid (18:3)','g','AI','minimum','Reference set','Exceeding an AI does not require reduction.'),
      nutrientRow('thiamin','Vitamins','Thiamin (B1)','mg','RDA','minimum','Reference set',''),
      nutrientRow('riboflavin','Vitamins','Riboflavin (B2)','mg','RDA','minimum','Reference set',''),
      nutrientRow('niacin','Vitamins','Niacin','mg NE','RDA','minimum','Reference set',''),
      nutrientRow('b6','Vitamins','Vitamin B6','mg','RDA','minimum','Reference set',''),
      nutrientRow('b12','Vitamins','Vitamin B12','mcg','RDA','minimum','Reference set','The adult RDA is in micrograms (mcg), not milligrams.'),
      nutrientRow('folate','Vitamins','Folate','mcg DFE','RDA','minimum','Reference set','Food folate (DFE) is not the same as the folic-acid UL.'),
      nutrientRow('vitc','Vitamins','Vitamin C','mg','RDA','minimum','Reference set (+35 mg if smoking)','Smoking status changes this reference and must be verified.'),
      nutrientRow('vitd','Vitamins','Vitamin D','mcg','RDA','minimum','Reference set','Dietary intake alone does not establish serum vitamin D status.'),
      nutrientRow('vita-rae','Vitamins','Vitamin A','mcg RAE','RDA','minimum','Reference set','Use RAE as the actionable comparison.'),
      nutrientRow('vita-iu','Vitamins','Vitamin A legacy value','IU','Non-comparable legacy unit','context','Source-dependent conversion','IU cannot be compared with RAE without knowing retinol vs carotenoid sources.'),
      nutrientRow('vitk','Vitamins','Vitamin K','mcg','AI','minimum','Reference set','No UL for food vitamin K; medication interactions need individual review.'),
      nutrientRow('vite','Vitamins','Vitamin E (alpha-tocopherol)','mg','RDA','minimum','Reference set',''),
      nutrientRow('calcium','Minerals','Calcium','mg','RDA','minimum','Reference set','Check that listed food sources are reliable calcium sources.'),
      nutrientRow('iron','Minerals','Iron','mg','RDA + UL context','bounded-min','Reference set; adult UL 45 mg','Above the RDA but below the UL does not by itself call for reduction.', null, 45),
      nutrientRow('magnesium','Minerals','Magnesium','mg','RDA','minimum','Reference set',''),
      nutrientRow('potassium','Minerals','Potassium','mg','AI','minimum','Reference set','Medications and kidney function matter before individual potassium advice.'),
      nutrientRow('zinc','Minerals','Zinc','mg','RDA','minimum','Reference set',''),
      nutrientRow('sodium','Minerals','Sodium','mg','AI + policy limit','bounded-min','AI 1,500 mg; DGA limit <2,300 mg','Sodium is reported in mg. The AI is not a ceiling; the policy limit is.', 1500, 2300),
      nutrientRow('water','Fluids','Total water','g ≈ mL','AI','minimum','Reference set (total water)','Total water includes beverages and moisture in foods; context matters.')
    ],
    foodGroups: [
      {id:'grains', name:'Grains', actual:null, goal:null, unit:'oz-eq', note:'Look at the whole-grain share, not only the total.'},
      {id:'vegetables', name:'Vegetables', actual:null, goal:null, unit:'cup-eq', note:'“Percent of goal” and “percent above goal” are different numbers.'},
      {id:'protein-foods', name:'Protein foods', actual:null, goal:null, unit:'oz-eq', note:'A reduction is a percent of current intake, not the percent above goal.'},
      {id:'fruit', name:'Fruit', actual:null, goal:null, unit:'cup-eq', note:'Percent of goal missing is not the same as percent increase needed.'},
      {id:'dairy', name:'Dairy / fortified alternatives', actual:null, goal:null, unit:'cup-eq', note:'Fortified soy alternatives may count, depending on the system.'},
      {id:'oils', name:'Oils', actual:null, goal:null, unit:'tsp', note:'Many reports state an oils goal without an intake value.'}
    ],
    reportSections: {executive:true, macros:true, foodGroups:true, vitamins:true, minerals:true, fluid:true, energy:true, validation:true, rde:true, actionPlan:true},
    rde: {minimalMechanism:'', outcomeBridge:'', rivalExplanations:'', falsificationRule:'', coInterventions:'', adaptiveResponse:'', ascertainmentChange:'', harmsOpportunity:'', humanApproval:''}
  };

  const RDE_PROMPTS = {
    minimalMechanism: 'What is the smallest mechanism that would link the recorded intake to a biological effect?',
    outcomeBridge: 'Food record → estimated intake → habitual intake → biological status → outcome. Which arrows have evidence?',
    rivalExplanations: 'Underreporting, atypical days, portion error, database mismatch, omitted supplements…',
    falsificationRule: 'What repeat record, measurement or assessment would make you revise the favored explanation?',
    coInterventions: 'Supplements, fortified foods, medications, illness, dieting, exercise or other changes in the same window.',
    adaptiveResponse: 'Could tracking itself have changed what was eaten or recorded?',
    ascertainmentChange: 'Database version, serving conversions, date range, brands or custom recipes that could shift values.',
    harmsOpportunity: 'Risks of unnecessary restriction, stigma, cost, culture, allergies, chronic disease, interactions.',
    humanApproval: 'Who must review before any individualized change?'
  };

  /* ---------- State ---------- */
  function loadState() {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (!saved) return applyReferenceSet(deepClone(defaultState));
      return mergeState(JSON.parse(saved));
    } catch (e) {
      return applyReferenceSet(deepClone(defaultState));
    }
  }
  function mergeState(data) {
    const base = deepClone(defaultState);
    const merged = {...base, ...data,
      profile: {...base.profile, ...(data.profile || {})},
      rde: {...base.rde, ...(data.rde || {})},
      reportSections: {...base.reportSections, ...(data.reportSections || {})}};
    if (!Array.isArray(merged.nutrients)) merged.nutrients = base.nutrients;
    if (!Array.isArray(merged.foodGroups)) merged.foodGroups = base.foodGroups;
    return merged;
  }
  let state = loadState();

  function saveState() {
    try { localStorage.setItem(STORAGE_KEY, JSON.stringify(state)); }
    catch (e) { toast(lang() === 'es' ? 'No se pudo guardar en este navegador; exporte JSON.' : 'Could not save in this browser; export JSON instead.'); }
  }

  function applyReferenceSet(target) {
    const set = REFERENCE_SETS[target.profile.referenceSet];
    if (!set) return target;
    for (const n of target.nutrients) {
      if (Object.prototype.hasOwnProperty.call(set, n.id)) n.min = set[n.id];
    }
    return target;
  }

  function syncDynamicReferences() {
    const p = state.profile;
    const energy = num(p.reportedEnergy, NaN);
    const energyRow = state.nutrients.find(n => n.id === 'energy');
    if (energyRow) {
      energyRow.actual = Number.isFinite(energy) ? energy : null;
      energyRow.min = known(p.energyTarget) ? num(p.energyTarget) : null;
    }
    const sat = state.nutrients.find(n => n.id === 'satfat');
    if (sat) sat.max = Number.isFinite(energy) && energy > 0 ? energy * 0.10 / 9 : null;
    const protein = state.nutrients.find(n => n.id === 'protein');
    if (protein) protein.min = known(p.weightLb) && num(p.weightLb) > 0 ? num(p.weightLb) / 2.2046226218 * 0.8 : null;
    if (p.referenceSet !== 'custom') {
      const vitc = state.nutrients.find(n => n.id === 'vitc');
      const set = REFERENCE_SETS[p.referenceSet];
      if (vitc && set) vitc.min = set.vitc + (p.smokingStatus === 'Yes' ? 35 : 0);
    }
  }

  /* ---------- Profile ---------- */
  function profileFields() {
    return [
      ['recordLabel','Record label (no names)','Etiqueta (sin nombres)','text'],
      ['recordStart','Record start — verify','Inicio del registro — verificar','date'],
      ['recordEnd','Record end — verify','Fin del registro — verificar','date'],
      ['daysRecorded','Days recorded','Días registrados','number'],
      ['age','Age — verify','Edad — verificar','number'],
      ['sex','Sex','Sexo','select',['','Male','Female','Other / specify']],
      ['heightIn','Height (in)','Estatura (pulg.)','number'],
      ['weightLb','Weight (lb)','Peso (lb)','number'],
      ['activity','Activity level','Nivel de actividad','select',['Verify','Sedentary','Low activity','Active','Very active']],
      ['smokingStatus','Smoking status — verify','Tabaquismo — verificar','select',['Verify','No','Yes','Former']],
      ['referenceSet','Reference set','Conjunto de referencia','select',Object.keys(REFERENCE_LABELS)],
      ['energyTarget','EER from report (kcal)','EER del informe (kcal)','number'],
      ['reportedEnergy','Reported intake (kcal/day)','Ingesta reportada (kcal/día)','number'],
      ['exerciseMinutes','Exercise minutes','Minutos de ejercicio','number'],
      ['exerciseKcalLow','Exercise kcal low','Ejercicio kcal (mín.)','number'],
      ['exerciseKcalHigh','Exercise kcal high','Ejercicio kcal (máx.)','number'],
      ['reportSource','Source provenance (e.g. original PDF kept)','Procedencia (p. ej., PDF original)','text']
    ];
  }

  function renderProfile() {
    const wrap = $('profileForm');
    wrap.innerHTML = profileFields().map(([key, en, es, type, options]) => {
      const value = state.profile[key] ?? '';
      const label = `<label for="profile-${key}">${bi(esc(en), esc(es))}</label>`;
      if (type === 'select') {
        const opts = options.map(o => `<option value="${esc(o)}" ${o === value ? 'selected' : ''}>${esc(key === 'referenceSet' ? REFERENCE_LABELS[o] : (o || '—'))}</option>`).join('');
        return `<div class="field">${label}<select id="profile-${key}" data-profile="${key}">${opts}</select></div>`;
      }
      const extra = type === 'number' ? 'step="any" min="0" inputmode="decimal"' : (key === 'recordLabel' ? 'maxlength="60" autocomplete="off"' : 'maxlength="200"');
      return `<div class="field">${label}<input id="profile-${key}" data-profile="${key}" type="${type}" value="${esc(value)}" ${extra}></div>`;
    }).join('');
    wrap.querySelectorAll('[data-profile]').forEach(el => el.addEventListener('change', () => {
      const key = el.dataset.profile;
      if (el.type === 'number') {
        const raw = el.value.trim();
        const value = raw === '' ? '' : Number(raw);
        if (raw !== '' && (!Number.isFinite(value) || value < 0)) {
          toast(lang() === 'es' ? 'Escriba un número no negativo o deje vacío.' : 'Enter a nonnegative number, or leave blank.');
          el.value = state.profile[key] ?? '';
          return;
        }
        state.profile[key] = raw === '' ? '' : value;
      } else {
        state.profile[key] = el.value;
      }
      if (key === 'referenceSet') applyReferenceSet(state);
      syncDynamicReferences();
      saveState();
      renderAllDerived();
    }));
    relabel();
  }

  function profileMissing() {
    const p = state.profile, missing = [];
    if (!known(p.age)) missing.push('age');
    if (!p.recordStart || !p.recordEnd || p.recordStart > p.recordEnd) missing.push('valid dates');
    if (p.smokingStatus === 'Verify') missing.push('smoking status');
    if (!known(p.weightLb)) missing.push('weight');
    if (!known(p.reportedEnergy)) missing.push('reported energy');
    if (!String(p.reportSource || '').trim()) missing.push('source provenance');
    return missing;
  }

  function updateProfileStatus() {
    const missing = profileMissing();
    const pill = $('profileStatus');
    if (!missing.length) { pill.className = 'status-pill ok'; pill.innerHTML = bi('Fields entered — verify source', 'Campos completos — verifique la fuente'); }
    else { pill.className = 'status-pill warn'; pill.innerHTML = bi(`${missing.length} field${missing.length === 1 ? '' : 's'} to verify`, `${missing.length} campo${missing.length === 1 ? '' : 's'} por verificar`); }
  }

  /* ---------- Metrics ---------- */
  function getMacroMetrics() {
    const val = id => num(state.nutrients.find(n => n.id === id)?.actual, NaN);
    const carb = val('carb'), protein = val('protein'), fat = val('fat');
    const reported = num(state.profile.reportedEnergy, NaN);
    const target = num(state.profile.energyTarget, NaN);
    const haveMacros = [carb, protein, fat].every(Number.isFinite);
    const carbKcal = carb * 4, proteinKcal = protein * 4, fatKcal = fat * 9;
    const derived = haveMacros ? carbKcal + proteinKcal + fatKcal : NaN;
    const ok = x => Number.isFinite(x) && x > 0;
    return {
      haveMacros, carb, protein, fat, reported, target, carbKcal, proteinKcal, fatKcal, derived,
      diff: derived - reported,
      carbReportedPct: ok(reported) ? carbKcal / reported * 100 : NaN,
      proteinReportedPct: ok(reported) ? proteinKcal / reported * 100 : NaN,
      fatReportedPct: ok(reported) ? fatKcal / reported * 100 : NaN,
      carbNormPct: ok(derived) ? carbKcal / derived * 100 : NaN,
      proteinNormPct: ok(derived) ? proteinKcal / derived * 100 : NaN,
      fatNormPct: ok(derived) ? fatKcal / derived * 100 : NaN,
      energyAdequacy: ok(target) ? reported / target * 100 : NaN,
      energyGap: target - reported,
      weightKg: num(state.profile.weightLb, NaN) / 2.2046226218
    };
  }

  function nutrientStatus(n) {
    const a = num(n.actual, NaN);
    if (!Number.isFinite(a)) return {label: bi('Not entered', 'Sin dato'), cls: 'neutral', percent: NaN};
    if (n.mode === 'context') return {label: bi('Context only', 'Solo contexto'), cls: 'neutral', percent: NaN};
    const min = num(n.min, NaN), max = num(n.max, NaN);
    if (n.mode === 'target') {
      if (!Number.isFinite(min)) return {label: bi('Reference missing', 'Falta referencia'), cls: 'neutral', percent: NaN};
      const p = pct(a, min);
      if (p < 80) return {label: bi('Below estimate', 'Por debajo del estimado'), cls: 'warn', percent: p};
      if (p > 120) return {label: bi('Above estimate', 'Por encima del estimado'), cls: 'info', percent: p};
      return {label: bi('Near estimate', 'Cerca del estimado'), cls: 'ok', percent: p};
    }
    if (n.mode === 'maximum') {
      if (!Number.isFinite(max)) return {label: bi('Limit needs energy', 'El límite requiere energía'), cls: 'neutral', percent: NaN};
      const p = pct(a, max);
      return a <= max ? {label: bi('Within limit', 'Dentro del límite'), cls: 'ok', percent: p} : {label: bi('Above limit', 'Sobre el límite'), cls: 'bad', percent: p};
    }
    if (n.mode === 'bounded-min') {
      if (Number.isFinite(max) && a > max) return {label: bi('Above upper limit', 'Sobre el límite superior'), cls: 'bad', percent: pct(a, min)};
      if (!Number.isFinite(min)) return {label: bi('Reference missing', 'Falta referencia'), cls: 'neutral', percent: NaN};
      if (a < min * 0.9) return {label: bi('Below reference', 'Bajo la referencia'), cls: 'warn', percent: pct(a, min)};
      if (a >= min) return {label: bi('Meets minimum; below upper limit', 'Cumple el mínimo; bajo el límite'), cls: 'ok', percent: pct(a, min)};
      return {label: bi('Near minimum', 'Cerca del mínimo'), cls: 'info', percent: pct(a, min)};
    }
    if (n.mode === 'minimum') {
      if (!Number.isFinite(min)) return {label: bi('Reference missing', 'Falta referencia'), cls: 'neutral', percent: NaN};
      const p = pct(a, min);
      if (p < 70) return {label: bi('Markedly below', 'Muy por debajo'), cls: 'bad', percent: p};
      if (p < 90) return {label: bi('Below reference', 'Bajo la referencia'), cls: 'warn', percent: p};
      if (p < 100) return {label: bi('Near reference', 'Cerca de la referencia'), cls: 'info', percent: p};
      return {label: bi('Meets/exceeds reference', 'Cumple o supera'), cls: 'ok', percent: p};
    }
    return {label: bi('Review', 'Revisar'), cls: 'neutral', percent: NaN};
  }

  const emptyNote = () => `<div class="alert info">${bi('Enter values from your report to see results here.', 'Escriba los valores de su informe para ver resultados aquí.')}</div>`;

  /* ---------- Dashboard ---------- */
  function renderKpis() {
    const m = getMacroMetrics();
    const flags = checks().filter(c => c.severity === 'Flag').length;
    const missing = profileMissing().length;
    const cards = [
      [bi('Reported energy','Energía reportada'), Number.isFinite(m.reported) ? `${round(m.reported, 0)} kcal` : '—', Number.isFinite(m.energyAdequacy) ? `${round(m.energyAdequacy, 1)}% EER` : bi('EER not entered','EER sin dato'), Number.isFinite(m.energyAdequacy) && m.energyAdequacy < 80 ? 'warn' : 'neutral'],
      [bi('4/4/9 macro total','Total 4/4/9'), Number.isFinite(m.derived) ? `${round(m.derived, 1)} kcal` : '—', Number.isFinite(m.diff) ? `${m.diff >= 0 ? '+' : ''}${round(m.diff, 1)} kcal vs reported` : bi('Needs macros + energy','Faltan macros y energía'), Number.isFinite(m.diff) && Math.abs(m.diff) > 10 ? 'warn' : 'neutral'],
      [bi('Macro distribution','Distribución'), Number.isFinite(m.carbNormPct) ? `${round(m.carbNormPct, 1)} / ${round(m.proteinNormPct, 1)} / ${round(m.fatNormPct, 1)}%` : '—', bi('Carbohydrate / protein / fat','Carbohidrato / proteína / grasa'), 'info'],
      [bi('Validation state','Estado de validación'), `${flags} ${lang() === 'es' ? 'alertas' : 'flags'}`, bi(`${missing} profile fields to verify`, `${missing} campos por verificar`), flags ? 'bad' : missing ? 'warn' : 'ok']
    ];
    $('kpiGrid').innerHTML = cards.map(([label, value, note, cls]) => `<div class="kpi"><div class="kpi-label">${label}</div><div class="kpi-value">${value}</div><div class="kpi-note"><span class="status-pill ${cls}">${note}</span></div></div>`).join('');
  }

  function renderMacroChart() {
    const m = getMacroMetrics();
    if (!Number.isFinite(m.carbNormPct)) {
      $('macroChart').innerHTML = emptyNote();
      $('macroAlerts').innerHTML = '';
      return;
    }
    const macros = [
      {name: bi('Carbohydrate','Carbohidrato'), value: m.carbNormPct, min: 45, max: 65, unit: `${round(m.carb, 1)} g`},
      {name: bi('Protein','Proteína'), value: m.proteinNormPct, min: 10, max: 35, unit: `${round(m.protein, 1)} g`},
      {name: bi('Fat','Grasa'), value: m.fatNormPct, min: 20, max: 35, unit: `${round(m.fat, 1)} g`}
    ];
    $('macroChart').innerHTML = macros.map(x => {
      const status = x.value < x.min || x.value > x.max ? 'warn' : 'ok';
      return `<div class="macro-row">
        <div><strong>${x.name}</strong><br><span class="small-note">AMDR ${x.min}–${x.max}%</span></div>
        <div class="bar-track" role="img" aria-label="${round(x.value, 1)}%">
          <div class="bar-range" data-left="${x.min}" data-width="${x.max - x.min}"></div>
          <div class="bar-fill" data-width="${Math.max(0, Math.min(100, x.value))}"></div>
        </div>
        <div class="macro-meta"><span class="status-pill ${status}">${round(x.value, 1)}%</span><br>${x.unit}</div>
      </div>`;
    }).join('');
    // CSP-safe: set geometry through the CSSOM rather than style attributes.
    $('macroChart').querySelectorAll('[data-width]').forEach(el => {
      el.style.width = `${el.dataset.width}%`;
      if (el.dataset.left) el.style.left = `${el.dataset.left}%`;
    });
    const alerts = [];
    if (Number.isFinite(m.diff) && Math.abs(m.diff) > 10) {
      alerts.push(`<div class="alert warn">${bi(`<strong>Denominator mismatch:</strong> the 4/4/9 total is ${round(m.derived, 1)} kcal, ${m.diff >= 0 ? 'above' : 'below'} reported energy by ${round(Math.abs(m.diff), 1)} kcal. Percentages using reported energy sum to ${round(m.carbReportedPct + m.proteinReportedPct + m.fatReportedPct, 1)}%; state which denominator you use.`, `<strong>Denominadores distintos:</strong> el total 4/4/9 es ${round(m.derived, 1)} kcal, ${round(Math.abs(m.diff), 1)} kcal ${m.diff >= 0 ? 'por encima' : 'por debajo'} de la energía reportada. Indique qué denominador usa.`)}</div>`);
    }
    if (m.carbNormPct < 45) {
      const g = m.derived * 0.45 / 4;
      alerts.push(`<div class="alert info">${bi(`<strong>Carbohydrate:</strong> at ${round(m.derived, 0)} kcal, 45% of energy is ${round(g, 1)} g—about ${round(g - m.carb, 1)} g (${round((g - m.carb) / m.carb * 100, 1)}%) above the recorded amount.`, `<strong>Carbohidrato:</strong> con ${round(m.derived, 0)} kcal, el 45% equivale a ${round(g, 1)} g, unos ${round(g - m.carb, 1)} g más que lo registrado.`)}</div>`);
    }
    if (m.fatNormPct > 35) {
      const g = m.derived * 0.35 / 9;
      alerts.push(`<div class="alert info">${bi(`<strong>Fat:</strong> at ${round(m.derived, 0)} kcal, 35% of energy is ${round(g, 1)} g; the recorded amount is ${round(m.fat - g, 1)} g above that. Adding carbohydrate-rich foods also lowers the fat percentage.`, `<strong>Grasa:</strong> con ${round(m.derived, 0)} kcal, el 35% equivale a ${round(g, 1)} g; lo registrado lo supera en ${round(m.fat - g, 1)} g.`)}</div>`);
    }
    $('macroAlerts').innerHTML = alerts.join('');
  }

  function renderPrioritySignals() {
    const nutrients = state.nutrients
      .filter(n => ['minimum', 'target'].includes(n.mode) && known(n.min) && known(n.actual))
      .map(n => ({name: esc(n.name), id: n.id, refType: n.refType, p: pct(n.actual, n.min)}));
    const groups = state.foodGroups
      .filter(g => known(g.actual) && known(g.goal) && num(g.goal) > 0)
      .map(g => ({name: esc(g.name), id: g.id, food: true, p: pct(g.actual, g.goal)}))
      .filter(g => g.p < 90);
    const items = [...nutrients, ...groups].filter(i => i.p < 100).sort((a, b) => a.p - b.p).slice(0, 9);
    if (!items.length) {
      $('prioritySignals').innerHTML = (nutrients.length || groups.length) ? `<div class="alert ok">${bi('No entered value is below its reference.', 'Ningún valor está bajo su referencia.')}</div>` : emptyNote();
      return;
    }
    $('prioritySignals').innerHTML = items.map(i => {
      const caveat = i.id === 'vitd' ? 'dietary intake ≠ serum status' : i.id === 'energy' ? 'EER gap ≠ diagnosed undernutrition' : i.food ? 'food-group screening' : `${esc(i.refType)} comparison`;
      return `<div class="alert ${i.p < 50 ? 'bad' : i.p < 80 ? 'warn' : 'info'}"><strong>${i.name}:</strong> ${round(i.p, 1)}% <span class="small-note">· ${caveat}</span></div>`;
    }).join('');
  }

  function gateDefinitions() {
    const m = getMacroMetrics();
    const p = state.profile;
    const profileComplete = !profileMissing().filter(x => x !== 'source provenance').length;
    const sourceClaimed = Boolean(String(p.reportSource || '').trim());
    const reproducible = Number.isFinite(m.diff) ? Math.abs(m.diff) <= 10 : null;
    return [
      {id:'G1', name:bi('Profile completeness','Perfil completo'), status:profileComplete?'Pass':'Fail', cls:profileComplete?'ok':'bad', note:profileComplete?bi('Core profile and date fields are present.','Perfil y fechas presentes.'):bi('Age, exact dates, smoking status, weight or reported energy still need entry.','Faltan edad, fechas, tabaquismo, peso o energía.')},
      {id:'G2', name:bi('Data provenance','Procedencia'), status:sourceClaimed?'Self-reported':'Fail', cls:sourceClaimed?'warn':'bad', note:sourceClaimed?bi('A source is declared; the original file still needs independent checking.','Fuente declarada; falta verificar el archivo original.'):bi('No source declared for the entered values.','No se declaró la fuente de los valores.')},
      {id:'G3', name:bi('Calculation reproducibility','Reproducibilidad de cálculos'), status:reproducible===null?'Pending':reproducible?'Pass':'Fail', cls:reproducible===null?'neutral':reproducible?'ok':'bad', note:reproducible===null?bi('Needs carbohydrate, protein, fat and reported energy.','Faltan carbohidrato, proteína, grasa y energía.'):bi(`4/4/9 energy differs from reported energy by ${round(Math.abs(m.diff), 1)} kcal.`, `Diferencia 4/4/9 vs. reportada: ${round(Math.abs(m.diff), 1)} kcal.`)},
      {id:'G4', name:bi('Reference taxonomy','Taxonomía de referencias'), status:'Conditional pass', cls:'warn', note:bi('RDA, AI, AMDR, EER, UL, food-group goals and policy limits are kept separate here; check the narrative keeps them separate too.','RDA, AI, AMDR, EER, UL, metas y límites se separan aquí; verifique que el texto también lo haga.')},
      {id:'G5', name:bi('Clinical inference','Inferencia clínica'), status:'Restricted', cls:'bad', note:bi('An intake record alone cannot support an eating-disorder, malnutrition, dehydration or deficiency diagnosis.','Un registro de ingesta no basta para diagnosticar trastorno alimentario, desnutrición, deshidratación ni deficiencia.')},
      {id:'G6', name:bi('Intervention and human approval','Intervención y aprobación humana'), status:'Pending', cls:'warn', note:bi('Food-based goals can be explored; supplements and disease-specific changes need qualified review.','Se pueden explorar metas con alimentos; suplementos y cambios por enfermedad requieren revisión calificada.')}
    ];
  }

  function renderGateSummary() {
    $('gateSummary').innerHTML = gateDefinitions().slice(0, 3).map(g => `<div class="phase-card"><span class="phase-status status-pill ${g.cls}">${esc(g.status)}</span><h3>${g.id} · ${g.name}</h3><p>${g.note}</p></div>`).join('');
  }

  /* ---------- Nutrient table ---------- */
  function renderNutrientTable() {
    const filter = $('nutrientCategoryFilter');
    const categories = ['All', ...new Set(state.nutrients.map(n => n.category))];
    const current = filter.value || 'All';
    filter.innerHTML = categories.map(c => `<option ${c === current ? 'selected' : ''}>${esc(c)}</option>`).join('');
    const visible = state.nutrients.filter(n => current === 'All' || n.category === current);
    const dynamic = new Set(['energy', 'satfat', 'protein']);
    $('nutrientTable').innerHTML = `
      <thead><tr><th>${bi('Category','Categoría')}</th><th>${bi('Nutrient','Nutriente')}</th><th>${bi('Recorded','Registrado')}</th><th>${bi('Reference','Referencia')}</th><th>% / status</th><th>${bi('Reference type','Tipo')}</th><th>${bi('Note','Nota')}</th></tr></thead>
      <tbody>${visible.map(n => {
        const s = nutrientStatus(n);
        let ref;
        if (n.mode === 'context') ref = '—';
        else if (dynamic.has(n.id)) ref = n.mode === 'maximum' ? `≤ ${round(n.max, 2)} ${esc(n.unit)}` : `${round(n.min, 2)} ${esc(n.unit)}`;
        else {
          const minInput = `<input class="cell-input ref" type="number" step="any" min="0" value="${esc(n.min ?? '')}" data-nutrient-min="${n.id}" aria-label="${esc(n.name)} reference">`;
          ref = n.mode === 'bounded-min' ? `${minInput}–${round(n.max, 0)} ${esc(n.unit)}` : `${minInput} ${esc(n.unit)}`;
        }
        const actualCell = n.id === 'energy'
          ? `${known(n.actual) ? round(n.actual, 1) : '—'} kcal<br><span class="small-note">${bi('from profile','del perfil')}</span>`
          : `<input class="cell-input" type="number" step="any" min="0" inputmode="decimal" value="${esc(n.actual ?? '')}" data-nutrient-actual="${n.id}" aria-label="${esc(n.name)}"> <span class="nowrap">${esc(n.unit)}</span>`;
        return `<tr>
          <td>${esc(n.category)}</td>
          <td><strong>${esc(n.name)}</strong></td>
          <td>${actualCell}</td>
          <td>${ref}<br><span class="small-note">${esc(n.reference)}</span></td>
          <td>${Number.isFinite(s.percent) ? `${round(s.percent, 1)}%<br>` : ''}<span class="status-pill ${s.cls}">${s.label}</span></td>
          <td>${esc(n.refType)}</td>
          <td>${esc(n.note || '—')}</td>
        </tr>`;
      }).join('')}</tbody>`;
    const readNumber = input => {
      const raw = input.value.trim();
      if (raw === '') return null;
      const v = Number(raw);
      return Number.isFinite(v) && v >= 0 ? v : undefined;
    };
    $('nutrientTable').querySelectorAll('[data-nutrient-actual]').forEach(input => input.addEventListener('change', () => {
      const n = state.nutrients.find(x => x.id === input.dataset.nutrientActual);
      const v = readNumber(input);
      if (v === undefined) { toast(lang() === 'es' ? 'Escriba un número no negativo o deje vacío.' : 'Enter a nonnegative number, or leave blank.'); renderNutrientTable(); return; }
      if (n) n.actual = v;
      saveState(); renderAllDerived();
    }));
    $('nutrientTable').querySelectorAll('[data-nutrient-min]').forEach(input => input.addEventListener('change', () => {
      const n = state.nutrients.find(x => x.id === input.dataset.nutrientMin);
      const v = readNumber(input);
      if (v === undefined) { toast(lang() === 'es' ? 'Escriba un número no negativo o deje vacío.' : 'Enter a nonnegative number, or leave blank.'); renderNutrientTable(); return; }
      if (n) { n.min = v; state.profile.referenceSet = 'custom'; }
      saveState(); renderProfile(); renderAllDerived();
    }));
    relabel();
  }

  /* ---------- Food groups ---------- */
  function renderFoodGroups() {
    $('foodGroupCards').innerHTML = state.foodGroups.map(g => {
      const haveBoth = known(g.actual) && known(g.goal) && num(g.goal) > 0;
      const a = num(g.actual), goal = num(g.goal);
      const p = haveBoth ? pct(a, goal) : NaN;
      const gap = goal - a;
      const cls = !haveBoth ? 'neutral' : p < 50 ? 'bad' : p < 90 ? 'warn' : p <= 115 ? 'ok' : 'info';
      let detail = '';
      if (haveBoth) {
        const missing = Math.max(0, gap) / goal * 100;
        const change = a > 0 ? gap / a * 100 : NaN;
        detail = `<p><strong>Gap:</strong> ${gap >= 0 ? '+' : ''}${round(gap, 3)} ${esc(g.unit)}; ${round(missing, 1)}% of goal missing; ${Number.isFinite(change) ? `${change >= 0 ? '+' : ''}${round(change, 1)}% change from current to reach goal` : 'current intake is zero'}.</p>`;
      }
      return `<div class="phase-card">
        <span class="phase-status status-pill ${cls}">${haveBoth ? `${round(p, 1)}% of goal` : bi('Enter goal and amount', 'Escriba meta y cantidad')}</span>
        <h3>${esc(g.name)}</h3>
        <div class="goal-inputs">
          <label>${bi('Recorded','Registrado')} (${esc(g.unit)})<input type="number" step="any" min="0" inputmode="decimal" value="${esc(g.actual ?? '')}" data-group="${g.id}" data-field="actual"></label>
          <label>${bi('Goal from report','Meta del informe')} (${esc(g.unit)})<input type="number" step="any" min="0" inputmode="decimal" value="${esc(g.goal ?? '')}" data-group="${g.id}" data-field="goal"></label>
        </div>
        ${detail}
        <p class="small-note">${esc(g.note)}</p>
      </div>`;
    }).join('');
    $('foodGroupCards').querySelectorAll('[data-group]').forEach(input => input.addEventListener('change', () => {
      const g = state.foodGroups.find(x => x.id === input.dataset.group);
      const raw = input.value.trim();
      const v = raw === '' ? null : Number(raw);
      if (v !== null && (!Number.isFinite(v) || v < 0)) { toast(lang() === 'es' ? 'Escriba un número no negativo.' : 'Enter a nonnegative number.'); renderFoodGroups(); return; }
      if (g) g[input.dataset.field] = v;
      saveState(); renderAllDerived();
    }));
    relabel();
  }

  /* ---------- Automated checks (generated from entries; no stored narrative) ---------- */
  function checks() {
    const m = getMacroMetrics();
    const p = state.profile;
    const byId = id => state.nutrients.find(n => n.id === id);
    const out = [];
    const entered = known(p.reportedEnergy) || state.nutrients.some(n => n.id !== 'energy' && known(n.actual));
    if (!entered) return out;
    const days = num(p.daysRecorded, NaN);
    if (Number.isFinite(days) && days < 7) out.push({severity:'Note', title:'Short record', text:`${round(days, 0)} recorded day(s) describe that period, not habitual intake. Repeat or extend the record before drawing conclusions.`});
    if (Number.isFinite(m.diff) && Math.abs(m.diff) > 10) out.push({severity:'Flag', title:'Macro energy does not reproduce', text:`4/4/9 gives ${round(m.derived, 1)} kcal, ${round(Math.abs(m.diff), 1)} kcal from the reported ${round(m.reported, 1)} kcal. Keep both values and name the denominator used for every percentage.`});
    if (Number.isFinite(m.carbNormPct)) {
      const outside = [];
      if (m.carbNormPct < 45 || m.carbNormPct > 65) outside.push(`carbohydrate ${round(m.carbNormPct, 1)}% (45–65%)`);
      if (m.proteinNormPct < 10 || m.proteinNormPct > 35) outside.push(`protein ${round(m.proteinNormPct, 1)}% (10–35%)`);
      if (m.fatNormPct < 20 || m.fatNormPct > 35) outside.push(`fat ${round(m.fatNormPct, 1)}% (20–35%)`);
      if (outside.length) out.push({severity:'Note', title:'Outside an AMDR', text:`${outside.join('; ')}. AMDR is a range of total energy—say “X% of energy,” not “X% of the AMDR.”`});
    }
    if (Number.isFinite(m.energyAdequacy) && m.energyAdequacy < 80) out.push({severity:'Flag', title:'Energy below the EER — wording', text:`Recorded energy is ${round(m.energyAdequacy, 1)}% of the EER. Describe it as “possible low recorded intake relative to the estimated requirement”; it does not diagnose undernutrition, an eating disorder or intentional restriction.`});
    const overRda = state.nutrients.filter(n => n.mode === 'minimum' && ['RDA', 'AI'].includes(n.refType) && known(n.actual) && known(n.min) && num(n.actual) > num(n.min));
    if (overRda.length) out.push({severity:'Note', title:'RDA/AI is not a ceiling', text:`Above reference: ${overRda.map(n => n.name).join(', ')}. Exceeding an RDA or AI is not evidence of excess; compare with a UL or policy limit before suggesting reduction.`});
    for (const n of state.nutrients.filter(x => x.mode === 'bounded-min' || x.mode === 'maximum')) {
      if (known(n.actual) && known(n.max) && num(n.actual) > num(n.max)) out.push({severity:'Flag', title:`${n.name} above ${n.mode === 'maximum' ? 'limit' : 'upper limit'}`, text:`${round(n.actual, 1)} ${n.unit} exceeds ${round(n.max, 1)} ${n.unit}. Check units and sources before interpreting.`});
    }
    const iu = byId('vita-iu'), rae = byId('vita-rae');
    if (known(iu?.actual) && !known(rae?.actual)) out.push({severity:'Flag', title:'Vitamin A only in IU', text:'Enter vitamin A as mcg RAE. IU values cannot be compared with the RDA without knowing the retinol vs carotenoid sources.'});
    const b12 = byId('b12');
    if (known(b12?.actual) && num(b12.actual) > 1000) out.push({severity:'Flag', title:'Vitamin B12 unit', text:'A value above 1,000 suggests a unit mix-up. The RDA is 2.4 mcg (micrograms).'});
    const sodium = byId('sodium');
    if (known(sodium?.actual) && num(sodium.actual) > 0 && num(sodium.actual) < 10) out.push({severity:'Flag', title:'Sodium unit', text:'Sodium is reported in mg. A value under 10 looks like grams; check the unit.'});
    if (p.smokingStatus === 'Verify') out.push({severity:'Note', title:'Vitamin C reference', text:'Smoking status is unverified. The reference adds 35 mg/day for people who smoke.'});
    if (known(p.exerciseKcalLow) || known(p.exerciseKcalHigh)) out.push({severity:'Note', title:'Exercise energy', text:'Exercise expenditure needs activity type, intensity and method. Do not subtract it again if the EER activity level already includes it.'});
    return out;
  }

  const COMMON_ERRORS = [
    ['RDA treated as an upper limit', 'Use the UL or a policy limit (e.g. sodium <2,300 mg) for “too much,” not the RDA or AI.'],
    ['Mixed units', 'mg vs mcg (vitamin B12), mg vs g (sodium), IU vs mcg RAE (vitamin A).'],
    ['“% of goal” vs “% above goal” vs “% change needed”', 'These are three different calculations; name which one you report.'],
    ['Diagnosis from intake alone', 'A short intake record cannot establish an eating disorder, deficiency, malnutrition or dehydration.'],
    ['Vitamin D mechanism', 'UVB converts skin 7-dehydrocholesterol to previtamin D3, then D3. D3 is not converted to D2; do not prescribe peak-hour sun from a diet report.'],
    ['Exact fluid prescriptions', 'The total-water AI includes food moisture and is a planning estimate, not an individual prescription.'],
    ['Unreliable nutrient sources', 'Check that suggested foods are dependable sources (e.g. turmeric and many bone broths are not major calcium sources).']
  ];

  function renderCorrections() {
    const list = checks();
    const flags = list.filter(c => c.severity === 'Flag').length;
    const pill = $('criticalCountPill');
    pill.className = `status-pill ${flags ? 'bad' : list.length ? 'warn' : 'neutral'}`;
    pill.textContent = `${flags} flag${flags === 1 ? '' : 's'} · ${list.length} total`;
    $('correctionGrid').innerHTML = list.length ? list.map(c => `<article class="correction-card">
        <span class="status-pill ${c.severity === 'Flag' ? 'bad' : 'info'}">${esc(c.severity)}</span>
        <h4>${esc(c.title)}</h4>
        <p>${esc(c.text)}</p>
      </article>`).join('') : emptyNote();
    $('commonErrorGrid').innerHTML = COMMON_ERRORS.map(([t, d]) => `<article class="correction-card"><h4>${esc(t)}</h4><p>${esc(d)}</p></article>`).join('');
    relabel();
  }

  /* ---------- RDE ---------- */
  function phaseDefinitions() {
    return [
      {n:'I', title:'Construct and participant grounding', status:'Define', cls:'warn', text:'Profile, reference standard, record dates, dietary context, culture, access, preferences, symptoms and goals.'},
      {n:'II', title:'Measurement and calculation validation', status:'Check', cls:'warn', text:'Units, denominators and reference categories; keep the original software export as the audit anchor.'},
      {n:'III', title:'Prospective prediction', status:'Not established', cls:'neutral', text:'A short average cannot establish persistence or predict biological status; repeat records and relevant measures are needed.'},
      {n:'IV', title:'Qualitative integration', status:'Document', cls:'neutral', text:'Food access, affordability, culture, schedule, preferences, appetite, symptoms, medication effects and reasons for the pattern.'},
      {n:'V', title:'Intervention / natural-experiment testing', status:'After baseline', cls:'neutral', text:'Test one or two feasible food-pattern changes with prespecified outcomes and a repeat report.'},
      {n:'VI', title:'Implementation and persistence', status:'Not started', cls:'neutral', text:'Adherence burden, cost, substitutions, household response, database changes and persistence beyond the first follow-up.'}
    ];
  }

  function renderRde() {
    $('phaseGrid').innerHTML = phaseDefinitions().map(p => `<div class="phase-card"><span class="phase-status status-pill ${p.cls}">${esc(p.status)}</span><h3>Phase ${p.n}: ${esc(p.title)}</h3><p>${esc(p.text)}</p></div>`).join('');
    $('gateRows').innerHTML = gateDefinitions().map(g => `<div class="gate-row"><div class="gate-id">${g.id}</div><div class="gate-name">${g.name}</div><span class="status-pill ${g.cls}">${esc(g.status)}</span><div class="gate-note">${g.note}</div></div>`).join('');
    const labels = {
      minimalMechanism:'Minimal sufficient mechanism', outcomeBridge:'Explicit outcome bridge', rivalExplanations:'Rival explanations', falsificationRule:'Prespecified revision / falsification rule',
      coInterventions:'Contemporaneous co-intervention inventory', adaptiveResponse:'Adaptive behavioral response', ascertainmentChange:'Ascertainment-change assessment', harmsOpportunity:'Harms and opportunity costs', humanApproval:'Human approval rule'
    };
    // Only rebuild the textareas when they are not being edited, so typing is never lost.
    const fields = $('rdeFields');
    if (!fields.contains(document.activeElement)) {
      fields.innerHTML = Object.entries(labels).map(([key, label]) => `<div class="field"><label for="rde-${key}">${esc(label)}</label><textarea id="rde-${key}" data-rde="${key}" maxlength="4000" placeholder="${esc(RDE_PROMPTS[key])}">${esc(state.rde[key] || '')}</textarea></div>`).join('');
    }
    relabel();
  }

  function saveRdeFields() {
    document.querySelectorAll('[data-rde]').forEach(el => { state.rde[el.dataset.rde] = el.value; });
    saveState();
    toast(lang() === 'es' ? 'Campos guardados en este dispositivo.' : 'Fields saved on this device.');
  }

  /* ---------- Report ---------- */
  function reportSectionLabels() {
    return {executive:['Executive interpretation','Interpretación general'], macros:['Macronutrients','Macronutrientes'], foodGroups:['Food groups','Grupos de alimentos'], vitamins:['Vitamins','Vitaminas'], minerals:['Minerals','Minerales'], fluid:['Fluid','Líquidos'], energy:['Energy and activity','Energía y actividad'], validation:['Automated checks','Revisiones automáticas'], rde:['Research ecosystem','Ecosistema de investigación'], actionPlan:['Measured action plan','Plan de acción medible']};
  }

  function renderReportChecks() {
    $('reportSectionChecks').innerHTML = Object.entries(reportSectionLabels()).map(([key, [en, es]]) => `<label class="check"><input type="checkbox" data-report-section="${key}" ${state.reportSections[key] ? 'checked' : ''}> ${bi(esc(en), esc(es))}</label>`).join('');
    document.querySelectorAll('[data-report-section]').forEach(el => el.addEventListener('change', () => {
      state.reportSections[el.dataset.reportSection] = el.checked;
      saveState(); generateReport();
    }));
    relabel();
  }

  function shortfalls(category, limit = 8) {
    return state.nutrients.filter(n => n.category === category && n.mode === 'minimum' && known(n.min) && known(n.actual))
      .map(n => ({...n, p: pct(n.actual, n.min)})).filter(n => n.p < 100).sort((a, b) => a.p - b.p).slice(0, limit);
  }
  const listOrNone = (items, none) => items.length ? items.join(', ') : none;

  function generateReport() {
    syncDynamicReferences();
    const m = getMacroMetrics();
    const p = state.profile;
    const sec = state.reportSections;
    const byId = id => state.nutrients.find(n => n.id === id);
    const reportDate = new Date().toLocaleDateString('en-US', {year:'numeric', month:'long', day:'numeric'});
    const dates = p.recordStart && p.recordEnd ? `${esc(p.recordStart)} to ${esc(p.recordEnd)}` : 'dates not entered';
    let html = `<h1>Diet Record Report — Checked Analysis</h1>
      <div class="meta"><strong>${esc(p.recordLabel || 'Unlabeled record')}</strong><br>Record: ${dates} · ${esc(p.daysRecorded || '?')} day(s) · Reference set: ${esc(REFERENCE_LABELS[p.referenceSet] || 'custom')}<br>Generated ${esc(reportDate)} · Nourish Atlas Diet Record Companion ${APP_VERSION} · educational screening only</div>`;
    const enteredCount = state.nutrients.filter(n => known(n.actual)).length + state.foodGroups.filter(g => known(g.actual)).length;
    if (!enteredCount) {
      html += '<p class="small-note">No values entered yet. Add your profile and nutrient totals, then run the report again.</p>';
      $('combinationReport').innerHTML = html;
      return;
    }

    if (sec.executive) {
      html += '<h2>Executive interpretation</h2>';
      if (Number.isFinite(m.energyAdequacy)) {
        html += `<p>The report lists an Estimated Energy Requirement of <strong>${round(m.target, 0)} kcal/day</strong> and a recorded average intake of <strong>${round(m.reported, 1)} kcal/day</strong>, or <strong>${round(m.energyAdequacy, 1)}%</strong> of that estimate (difference ${round(m.energyGap, 1)} kcal/day).</p>`;
      } else {
        html += '<p>Energy comparison unavailable: enter both the EER and reported intake.</p>';
      }
      html += `<p>This is a ${esc(p.daysRecorded || 'short')}-day record. It can suggest follow-up targets but does <strong>not</strong> establish habitual intake, deficiency, malnutrition, dehydration or an eating disorder. ${profileMissing().length ? `Still to verify: ${esc(profileMissing().join(', '))}.` : ''}</p>`;
    }

    if (sec.macros) {
      html += '<h2>Macronutrients</h2>';
      if (m.haveMacros) {
        html += `<p>Carbohydrate <strong>${round(m.carb, 1)} g</strong>, protein <strong>${round(m.protein, 1)} g</strong>, fat <strong>${round(m.fat, 1)} g</strong>. The 4/4/9 calculation gives <strong>${round(m.derived, 1)} kcal</strong>${Number.isFinite(m.diff) ? `, ${round(Math.abs(m.diff), 1)} kcal ${m.diff >= 0 ? 'above' : 'below'} the reported total` : ''}.</p>
          <p>Normalized distribution: <strong>${round(m.carbNormPct, 1)}% carbohydrate</strong> (AMDR 45–65%), <strong>${round(m.proteinNormPct, 1)}% protein</strong> (10–35%), <strong>${round(m.fatNormPct, 1)}% fat</strong> (20–35%).</p>`;
        const prot = byId('protein');
        if (known(prot?.min)) html += `<p>Protein is ${round(pct(m.protein, prot.min), 1)}% of the 0.8 g/kg RDA (${round(prot.min, 1)} g for ${round(m.weightKg, 1)} kg). The RDA is a minimum, not a ceiling. If you compare against the 2025–2030 Dietary Guidelines protein goal (1.2–1.6 g/kg/day ≈ ${round(m.weightKg * 1.2, 1)}–${round(m.weightKg * 1.6, 1)} g), name it as a separate standard.</p>`;
        const sat = byId('satfat');
        if (known(sat?.actual) && Number.isFinite(m.reported) && m.reported > 0) html += `<p>Saturated fat was ${round(sat.actual, 1)} g, about ${round(sat.actual * 9 / m.reported * 100, 1)}% of reported energy (general limit &lt;10%).</p>`;
      } else {
        html += '<p>Enter carbohydrate, protein and fat to calculate the distribution.</p>';
      }
    }

    if (sec.foodGroups) {
      const rows = state.foodGroups.filter(g => known(g.actual) && known(g.goal) && num(g.goal) > 0);
      html += '<h2>Food groups</h2>';
      html += rows.length ? `<ul>${rows.map(g => `<li>${esc(g.name)}: ${round(g.actual, 2)} of ${round(g.goal, 2)} ${esc(g.unit)} (${round(pct(g.actual, g.goal), 1)}% of goal)</li>`).join('')}</ul><p class="small-note">Food-group goals are planning tools; interpret with food quality, energy needs, culture, cost, allergies and health context.</p>` : '<p>No food-group goals and amounts entered.</p>';
    }

    if (sec.vitamins) {
      const v = shortfalls('Vitamins');
      html += `<h2>Vitamin screening</h2><p>Below the selected RDA/AI: ${listOrNone(v.map(n => `${esc(n.name)} ${round(n.p, 1)}%`), 'none among entered values')}. These are intake comparisons, not laboratory findings.</p>`;
    }

    if (sec.minerals) {
      const mn = shortfalls('Minerals');
      html += `<h2>Mineral screening</h2><p>Below the selected RDA/AI: ${listOrNone(mn.map(n => `${esc(n.name)} ${round(n.p, 1)}%`), 'none among entered values')}.</p>`;
      const sodium = byId('sodium');
      if (known(sodium?.actual)) html += `<p>Sodium was ${round(sodium.actual, 0)} mg/day (AI 1,500 mg; general limit &lt;2,300 mg for ages 14+).</p>`;
    }

    if (sec.fluid) {
      const w = byId('water');
      if (known(w?.actual)) html += `<h2>Fluid intake</h2><p>Total water ${round(w.actual, 0)} g (≈ mL)${known(w.min) ? `, ${round(pct(w.actual, w.min), 1)}% of the ${round(w.min, 0)} mL AI` : ''}. The AI includes beverages and food moisture and is not an individual prescription.</p>`;
    }

    if (sec.energy && (known(p.exerciseMinutes) || known(p.exerciseKcalLow))) {
      html += `<h2>Energy and activity</h2><p>Exercise listed: ${round(p.exerciseMinutes, 0)} min, ${round(p.exerciseKcalLow, 0)}–${round(p.exerciseKcalHigh, 0)} kcal. Validate type, intensity and estimation method; do not subtract exercise twice if the EER activity level already includes it.</p>`;
    }

    if (sec.validation) {
      const list = checks();
      html += `<h2>Automated checks</h2>${list.length ? `<ul>${list.map(c => `<li><strong>${esc(c.severity)} — ${esc(c.title)}:</strong> ${esc(c.text)}</li>`).join('')}</ul>` : '<p>No automated flags for the entered values.</p>'}`;
    }

    if (sec.rde) {
      const filled = Object.entries(state.rde).filter(([, v]) => String(v || '').trim());
      html += '<h2>Research-program status</h2><p><strong>Epistemic state:</strong> entered values → calculation-checked → screening interpretation only → human review required.</p>';
      const names = {minimalMechanism:'Minimal mechanism', outcomeBridge:'Outcome bridge', rivalExplanations:'Rival explanations', falsificationRule:'Revision rule', coInterventions:'Co-interventions', adaptiveResponse:'Adaptive response', ascertainmentChange:'Ascertainment change', harmsOpportunity:'Harms and opportunity costs', humanApproval:'Human approval'};
      html += filled.length ? filled.map(([k, v]) => `<p><strong>${esc(names[k] || k)}:</strong> ${esc(v)}</p>`).join('') : '<p class="small-note">RDE fields not yet completed.</p>';
    }

    if (sec.actionPlan) html += `<h2>Measured action plan for the next record</h2>
      <ol>
        <li>Keep the original report and the exact date range.</li>
        <li>Verify age, smoking status, supplements, fortified foods, conditions, medications, exercise method and that every food and beverage was entered.</li>
        <li>Repeat the record over another representative period before treating it as habitual intake.</li>
        <li>Choose one or two feasible food-pattern goals, then rerun the same report with the same definitions.</li>
        <li>Track outcomes and harms that matter: hunger, energy, GI tolerance, cost, adherence burden, unwanted restriction and clinician-directed measures.</li>
      </ol>
      <p><strong>Human-review rule:</strong> supplements, disease-specific sodium/potassium/protein changes and any eating-disorder concern need qualified clinical assessment.</p>`;

    html += '<h2>Selected references</h2><p class="small-note">National Academies Dietary Reference Intakes; NIH Office of Dietary Supplements; Dietary Guidelines for Americans 2025–2030; Cengage Diet &amp; Wellness Plus report help. Links are in Sources &amp; limits.</p>';
    $('combinationReport').innerHTML = html;
  }

  /* ---------- Weekly snapshots ---------- */
  function getSnapshots() {
    try { const s = JSON.parse(localStorage.getItem(SNAPSHOT_KEY) || '[]'); return Array.isArray(s) ? s : []; } catch { return []; }
  }

  function renderWeekly() {
    const now = new Date();
    const monday = new Date(now); monday.setDate(now.getDate() - ((now.getDay() + 6) % 7));
    const sunday = new Date(monday); sunday.setDate(monday.getDate() + 6);
    const fmt = (d, l) => d.toLocaleDateString(l, {month:'long', day:'numeric', year:'numeric'});
    $('weekRangeText').innerHTML = bi(`${fmt(monday, 'en-US')} through ${fmt(sunday, 'en-US')} · this device’s calendar.`, `Del ${fmt(monday, 'es')} al ${fmt(sunday, 'es')} · calendario de este dispositivo.`);
    renderSnapshots();
  }

  function saveSnapshot() {
    const snapshots = getSnapshots();
    const m = getMacroMetrics();
    snapshots.unshift({
      id: (window.crypto && typeof crypto.randomUUID === 'function') ? crypto.randomUUID() : `${Date.now()}-${Math.random().toString(36).slice(2)}`,
      savedAt: new Date().toISOString(), recordStart: state.profile.recordStart, recordEnd: state.profile.recordEnd,
      energy: m.reported, energyAdequacy: m.energyAdequacy, data: deepClone(state)
    });
    try { localStorage.setItem(SNAPSHOT_KEY, JSON.stringify(snapshots.slice(0, 20))); }
    catch (e) { toast(lang() === 'es' ? 'No se pudo guardar; exporte JSON.' : 'Snapshot could not be saved; export JSON instead.'); return; }
    renderSnapshots();
    toast(lang() === 'es' ? 'Instantánea guardada en este navegador.' : 'Snapshot saved in this browser.');
  }

  function renderSnapshots() {
    const list = getSnapshots();
    const el = $('snapshotList');
    if (!list.length) { el.innerHTML = `<div class="alert info">${bi('No snapshots yet.', 'Aún no hay instantáneas.')}</div>`; relabel(); return; }
    el.innerHTML = list.map(s => `<div class="snapshot"><div><strong>${esc(new Date(s.savedAt).toLocaleString())}</strong><br><span class="small-note">${esc(s.recordStart || 'dates not entered')} → ${esc(s.recordEnd || 'dates not entered')} · ${round(s.energy, 0)} kcal · ${round(s.energyAdequacy, 1)}% EER</span></div><div class="row-actions"><button type="button" class="btn small" data-load-snapshot="${esc(s.id)}">${bi('Load','Cargar')}</button><button type="button" class="btn small" data-export-snapshot="${esc(s.id)}">${bi('Export','Exportar')}</button></div></div>`).join('');
    el.querySelectorAll('[data-load-snapshot]').forEach(btn => btn.addEventListener('click', () => {
      const snap = list.find(s => s.id === btn.dataset.loadSnapshot);
      if (snap && snap.data && validRecord(snap.data)) { state = mergeState(snap.data); saveState(); renderAll(); toast(lang() === 'es' ? 'Instantánea cargada.' : 'Snapshot loaded.'); }
    }));
    el.querySelectorAll('[data-export-snapshot]').forEach(btn => btn.addEventListener('click', () => {
      const snap = list.find(s => s.id === btn.dataset.exportSnapshot);
      if (snap) download(`diet_record_snapshot_${String(snap.savedAt).slice(0, 10)}.json`, JSON.stringify(snap, null, 2), 'application/json');
    }));
    relabel();
  }

  /* ---------- Sources ---------- */
  function renderSources() {
    const sources = [
      {title:'NIH ODS — Nutrient Recommendations and Databases', url:'https://ods.od.nih.gov/HealthInformation/nutrientrecommendations.aspx', text:'Definitions of RDA, AI, EAR and UL, with links to the National Academies DRI tables used for the built-in reference sets.'},
      {title:'National Academies — Macronutrient DRIs', url:'https://www.nationalacademies.org/projects/HMD-FNB-18-P-119/publication/10490', text:'Energy, carbohydrate, fiber, fat, protein and AMDR concepts.'},
      {title:'NIH ODS — Vitamin D Health Professional Fact Sheet', url:'https://ods.od.nih.gov/factsheets/VitaminD-HealthProfessional/', text:'Vitamin D forms, food sources, serum 25(OH)D and the UVB pathway.'},
      {title:'Dietary Guidelines for Americans, 2025–2030', url:'https://cdn.realfood.gov/DGA.pdf', text:'Current federal food-based guidance, including protein goals, saturated fat and the sodium limit.'},
      {title:'Cengage — Diet & Wellness Plus Reports', url:'https://help.cengage.com/mindtap/mt-student/diet-wellness/generate-reports.html', text:'Official instructions for generating reports after tracking intake and activity.'},
      {title:'Cengage — Complete Report Assignments', url:'https://help.cengage.com/mindtap/mt-student/diet-wellness/complete-report-assignments.html', text:'Official workflow for assignment access, date ranges and submission.'}
    ];
    $('sourceGrid').innerHTML = sources.map(s => `<div class="source-card"><h3>${esc(s.title)}</h3><p>${esc(s.text)}</p><p><a href="${esc(s.url)}" target="_blank" rel="noopener noreferrer">${bi('Open source ↗', 'Abrir fuente ↗')}</a></p></div>`).join('');
    relabel();
  }

  /* ---------- Render orchestration ---------- */
  function renderAllDerived() {
    syncDynamicReferences();
    updateProfileStatus();
    renderKpis();
    renderMacroChart();
    renderPrioritySignals();
    renderGateSummary();
    renderNutrientTable();
    renderFoodGroups();
    renderCorrections();
    renderRde();
    generateReport();
    relabel();
  }

  function renderAll() {
    syncDynamicReferences();
    renderProfile();
    renderReportChecks();
    renderSources();
    renderWeekly();
    renderAllDerived();
  }

  /* ---------- Import / export ---------- */
  function exportState() {
    const payload = {
      schema_version: SCHEMA_VERSION, app_version: APP_VERSION, exported_at: new Date().toISOString(),
      provenance_verified: false, approval_status: 'NOT_APPROVED', evidence_state: 'SCREENING_ONLY',
      epistemic_status: 'CALCULATION_CHECKED_SOURCE_UNVERIFIED_HUMAN_REVIEW_REQUIRED',
      storage: 'device-only localStorage; not uploaded to Nourish Atlas',
      ...deepClone(state),
      derived: {macros: getMacroMetrics(), gates: gateDefinitions().map(g => ({id: g.id, status: g.status})), checks: checks()}
    };
    download('diet_record_companion.json', JSON.stringify(payload, null, 2), 'application/json');
  }

  function exportCsv() {
    const rows = [['category','nutrient','actual','unit','reference_type','reference_min','reference_max','mode','reference','note']];
    state.nutrients.forEach(n => rows.push([n.category, n.name, n.actual, n.unit, n.refType, n.min ?? '', n.max ?? '', n.mode, n.reference, n.note]));
    // Prefix cells that a spreadsheet could read as formulas.
    const cell = v => { let s = String(v ?? ''); if (/^\s*[=+\-@]/.test(s) && !/^\s*-?\d/.test(s)) s = `'${s}`; return `"${s.replace(/"/g, '""')}"`; };
    download('diet_record_nutrients.csv', rows.map(r => r.map(cell).join(',')).join('\n'), 'text/csv');
  }

  function downloadReportHtml() {
    const body = $('combinationReport').innerHTML;
    const file = `<!doctype html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Diet Record Report</title><style>body{font-family:Arial,sans-serif;max-width:900px;margin:40px auto;padding:0 24px;line-height:1.55;color:#172033}h1{color:#176c5b}h2{margin-top:1.6em;border-bottom:1px solid #ccc;padding-bottom:4px}.meta,.small-note{color:#596579;font-size:.9em}</style></head><body>${body}</body></html>`;
    download('diet_record_report.html', file, 'text/html');
  }

  async function copyReport() {
    try { await navigator.clipboard.writeText($('combinationReport').innerText); toast(lang() === 'es' ? 'Texto copiado.' : 'Report text copied.'); }
    catch { toast(lang() === 'es' ? 'El navegador bloqueó el portapapeles.' : 'Clipboard access was blocked; select the text manually.'); }
  }

  function clearAll() {
    const msg = lang() === 'es'
      ? '¿Borrar el registro, las notas RDE y todas las instantáneas de este dispositivo? Exporte una copia primero si la necesita.'
      : 'Clear the record, RDE notes and all snapshots from this device? Export a backup first if you need one.';
    if (!confirm(msg)) return;
    try { localStorage.removeItem(STORAGE_KEY); localStorage.removeItem(SNAPSHOT_KEY); } catch {}
    state = applyReferenceSet(deepClone(defaultState));
    renderAll();
    toast(lang() === 'es' ? 'Datos borrados de este dispositivo.' : 'Data cleared from this device.');
  }

  function validRecord(data) {
    if (!data || typeof data !== 'object' || !data.profile || typeof data.profile !== 'object') return false;
    if (!Array.isArray(data.nutrients) || !Array.isArray(data.foodGroups)) return false;
    if (data.nutrients.length > 100 || data.foodGroups.length > 30) return false;
    const okNumber = v => v === null || v === undefined || v === '' || (Number.isFinite(Number(v)) && Number(v) >= 0);
    const numericProfileFields = ['age','heightIn','weightLb','daysRecorded','energyTarget','reportedEnergy','exerciseMinutes','exerciseKcalLow','exerciseKcalHigh'];
    for (const key of numericProfileFields) {
      if (!okNumber(data.profile[key])) return false;
    }
    const datePattern = /^\d{4}-\d{2}-\d{2}$/;
    for (const key of ['recordStart','recordEnd']) {
      if (data.profile[key] !== undefined && data.profile[key] !== '' && (typeof data.profile[key] !== 'string' || !datePattern.test(data.profile[key]))) return false;
    }
    if (data.profile.recordStart && data.profile.recordEnd && data.profile.recordStart > data.profile.recordEnd) return false;
    for (const key of ['recordLabel','sex','activity','smokingStatus','referenceSet','reportSource']) {
      if (data.profile[key] !== undefined && (typeof data.profile[key] !== 'string' || data.profile[key].length > 500)) return false;
    }
    const nutrientIds = new Set();
    const foodIds = new Set();
    for (const n of data.nutrients) if (!n || typeof n.id !== 'string' || !okNumber(n.actual) || !okNumber(n.min) || !okNumber(n.max)) return false;
    for (const n of data.nutrients) {
      if (!n.id || n.id.length > 100 || nutrientIds.has(n.id)) return false;
      nutrientIds.add(n.id);
    }
    for (const g of data.foodGroups) {
      if (!g || typeof g.id !== 'string' || g.id.length > 100 || foodIds.has(g.id) || !okNumber(g.actual) || !okNumber(g.goal)) return false;
      foodIds.add(g.id);
    }
    if (data.rde && typeof data.rde === 'object') {
      for (const value of Object.values(data.rde)) if (typeof value !== 'string' || value.length > 4000) return false;
    } else if (data.rde !== undefined) return false;
    if (data.reportSections && typeof data.reportSections === 'object') {
      for (const value of Object.values(data.reportSections)) if (typeof value !== 'boolean') return false;
    } else if (data.reportSections !== undefined) return false;
    return true;
  }

  async function importJson(event) {
    const file = event.target.files && event.target.files[0];
    event.target.value = '';
    if (!file) return;
    try {
      if (file.size > 2000000) throw Error('file exceeds 2 MB');
      const parsed = JSON.parse(await file.text());
      const data = parsed.profile && parsed.nutrients ? parsed : parsed.data;
      if (!validRecord(data)) throw Error('unsupported or invalid structure');
      const ask = lang() === 'es' ? '¿Importar este registro? Reemplazará los datos actuales de este dispositivo.' : 'Import this record? It replaces the current data on this device.';
      if (!confirm(ask)) return;
      const keep = ({profile, nutrients, foodGroups, reportSections, rde}) => ({profile, nutrients, foodGroups, reportSections, rde});
      state = mergeState(keep(data));
      saveState(); renderAll();
      toast(lang() === 'es' ? 'Registro importado. Falta verificar la fuente.' : 'Record imported. Source verification still pending.');
    } catch (e) {
      toast((lang() === 'es' ? 'Importación rechazada: ' : 'Import rejected: ') + e.message);
    }
  }

  /* ---------- UI ---------- */
  function toast(message) {
    const el = $('toast');
    el.textContent = message;
    el.classList.add('show');
    clearTimeout(el._timer);
    el._timer = setTimeout(() => el.classList.remove('show'), 2600);
  }

  function showView(name) {
    document.querySelectorAll('.view').forEach(v => v.classList.toggle('active', v.id === `view-${name}`));
    document.querySelectorAll('.nav-btn').forEach(b => {
      const on = b.dataset.view === name;
      b.classList.toggle('active', on);
      if (on) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
    });
    if (name === 'combination') generateReport();
    window.scrollTo({top: 0, behavior: 'smooth'});
  }

  function init() {
    document.querySelectorAll('.nav-btn').forEach(btn => btn.addEventListener('click', () => showView(btn.dataset.view)));
    document.querySelectorAll('[data-go]').forEach(btn => btn.addEventListener('click', () => showView(btn.dataset.go)));
    $('topRunBtn').addEventListener('click', () => { generateReport(); showView('combination'); });
    $('runReportBtn').addEventListener('click', () => { generateReport(); toast(lang() === 'es' ? 'Informe generado.' : 'Report generated.'); });
    $('topPrintBtn').addEventListener('click', () => { generateReport(); showView('combination'); setTimeout(() => window.print(), 180); });
    $('topExportBtn').addEventListener('click', exportState);
    $('topResetBtn').addEventListener('click', clearAll);
    $('topImportBtn').addEventListener('click', () => $('importJsonFile').click());
    $('importJsonFile').addEventListener('change', importJson);
    $('copyReportBtn').addEventListener('click', copyReport);
    $('downloadReportBtn').addEventListener('click', downloadReportHtml);
    $('downloadCsvBtn').addEventListener('click', exportCsv);
    $('nutrientCategoryFilter').addEventListener('change', renderNutrientTable);
    $('saveRdeBtn').addEventListener('click', saveRdeFields);
    $('saveSnapshotBtn').addEventListener('click', saveSnapshot);
    $('clearSnapshotsBtn').addEventListener('click', () => {
      if (confirm(lang() === 'es' ? '¿Borrar todas las instantáneas de este navegador?' : 'Clear all saved snapshots from this browser?')) {
        try { localStorage.removeItem(SNAPSHOT_KEY); } catch {}
        renderSnapshots();
      }
    });
    document.addEventListener('atlas-language-change', () => setTimeout(() => { renderKpis(); renderCorrections(); }, 0));
    renderAll();
  }

  window.dietRecordCompanion = {defaultState: deepClone(defaultState), checks, getMacroMetrics, nutrientStatus, validRecord};
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
