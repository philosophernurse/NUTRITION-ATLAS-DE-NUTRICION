'use strict';
// Nutrient gaps and nutritionally similar foods (adapted from Nutri-ATLAS, arXiv:2609.32803).
// General FDA Daily Values only; no personal, allergy or disease tailoring.
(() => {
  const $ = id => document.getElementById(id);
  const es = () => (document.documentElement.lang || 'en').startsWith('es');
  const L = (en, sp) => (es() ? sp : en);
  const el = (tag, text, cls) => { const n = document.createElement(tag); if (text != null) n.textContent = String(text); if (cls) n.className = cls; return n; };
  const pick = obj => (obj && typeof obj === 'object' ? (es() ? obj.es : obj.en) ?? obj.en : String(obj ?? ''));
  const num = v => Number(v).toLocaleString(es() ? 'es' : 'en', {maximumFractionDigits: 1});

  async function identity() {
    const res = await fetch('/api/auth/me', {credentials: 'same-origin', headers: {Accept: 'application/json'}});
    if (!res.ok) throw new Error(L('Session unavailable. Reload the page.', 'Sesión no disponible. Recargue la página.'));
    const me = await res.json();
    me.guest = me.guest || String(me.email || '').endsWith('@guest.nourish.invalid');
    return me;
  }

  async function journalEntries(me, day) {
    const path = '/api/intake?day=' + encodeURIComponent(day);
    if (me.guest && window.atlasGuestJournal) return window.atlasGuestJournal.request(path, {});
    const res = await fetch(path, {credentials: 'same-origin', headers: {Accept: 'application/json'}});
    if (!res.ok) throw new Error('HTTP ' + res.status);
    return res.json();
  }

  async function postJSON(path, body, csrf) {
    const res = await fetch(path, {method: 'POST', credentials: 'same-origin',
      headers: {Accept: 'application/json', 'Content-Type': 'application/json', 'X-CSRF-Token': csrf},
      body: JSON.stringify(body)});
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error(typeof data.detail === 'string' ? data.detail : 'HTTP ' + res.status);
    return data;
  }

  function searchFood(description) {
    const query = $('query');
    const form = $('searchForm');
    const tab = document.querySelector('.tabs button[data-tab="foods"]');
    if (!query || !form) return;
    if (tab) tab.click();
    query.value = description.replace(/,.*$/, '');
    form.requestSubmit();
  }

  // ---------- Journal: nutrient gaps ----------
  let gapPanel;
  function buildGapPanel() {
    const view = $('view-journal');
    if (!view || gapPanel) return;
    gapPanel = el('section', null, 'panel');
    gapPanel.id = 'nutrientGapPanel';
    gapPanel.setAttribute('aria-labelledby', 'nutrientGapTitle');
    gapPanel.append(el('div', null, 'section-kicker'), el('h2'), el('p', null, 'muted'), el('button', null, 'secondary'),
      el('p', null, 'status'), el('div'));
    gapPanel.querySelector('h2').id = 'nutrientGapTitle';
    const button = gapPanel.querySelector('button');
    button.type = 'button';
    button.addEventListener('click', runGaps);
    gapPanel.querySelector('.status').setAttribute('role', 'status');
    view.append(gapPanel);
    paintGapPanel();
  }

  function paintGapPanel() {
    if (!gapPanel) return;
    gapPanel.querySelector('.section-kicker').textContent = L('06 / NUTRIENT GAPS', '06 / BRECHAS DE NUTRIENTES');
    gapPanel.querySelector('h2').textContent = L('Lowest nutrients so far today', 'Nutrientes más bajos en el día');
    gapPanel.querySelector('p.muted').textContent = L(
      'Compares the day’s logged foods with general FDA Daily Values, then lists stored USDA foods that give at least 10% of the Daily Value per 100 g. Not a personal target; missing values count as unknown, not low. Not medical or dietary advice.',
      'Compara los alimentos registrados del día con los Valores Diarios generales de la FDA y muestra alimentos del USDA almacenados que aportan al menos 10 % del Valor Diario por 100 g. No es una meta personal; los valores faltantes se consideran desconocidos, no bajos. No es consejo médico ni dietético.');
    gapPanel.querySelector('button').textContent = L('Check nutrient gaps', 'Revisar brechas de nutrientes');
  }

  async function runGaps() {
    const status = gapPanel.querySelector('.status');
    const out = gapPanel.querySelector('div:last-child');
    const button = gapPanel.querySelector('button');
    const day = $('day')?.value;
    out.replaceChildren();
    if (!day) { status.textContent = L('Choose a date first.', 'Primero elija una fecha.'); return; }
    button.disabled = true;
    status.textContent = L('Checking…', 'Revisando…');
    try {
      const me = await identity();
      const rows = await journalEntries(me, day);
      const entries = rows.map(r => ({snapshot_id: Number(r.snapshot_id), grams: String(r.grams)}));
      const result = await postJSON('/api/nutrition/gaps', {entries}, me.csrf);
      renderGaps(result, out, status);
    } catch (error) {
      status.textContent = error.message;
    } finally {
      button.disabled = false;
    }
  }

  function renderGaps(result, out, status) {
    if (!result.entry_count) {
      status.textContent = L('No foods logged for this date, so nothing can be compared.', 'No hay alimentos registrados en esta fecha; no hay nada que comparar.');
      return;
    }
    const unknown = result.nutrients.filter(n => n.coverage !== 'complete').map(n => pick(n.name));
    status.textContent = result.gaps.length
      ? L('Based on ' + result.entry_count + ' logged food(s).', 'Según ' + result.entry_count + ' alimento(s) registrado(s).')
      : L('No tracked nutrient is below its general Daily Value with complete data.', 'Ningún nutriente con datos completos está por debajo de su Valor Diario general.');
    for (const gap of result.gaps) {
      const card = el('article', null, 'record-card');
      card.append(el('strong', pick(gap.name) + ' · ' + num(gap.percent_daily_value) + '% ' + L('of Daily Value', 'del Valor Diario')),
        el('small', num(gap.measured_total) + ' / ' + num(gap.daily_value) + ' ' + gap.unit));
      if (!gap.suggestions.length) {
        card.append(el('p', L('No stored food gives at least 10% of the Daily Value per 100 g yet.', 'Aún ningún alimento almacenado aporta al menos 10 % del Valor Diario por 100 g.'), 'muted'));
      } else {
        const list = el('ul');
        for (const s of gap.suggestions) {
          const item = el('li');
          const b = el('button', s.description, 'secondary');
          b.type = 'button';
          b.title = L('Search this food in the Explorer', 'Buscar este alimento en el explorador');
          b.addEventListener('click', () => searchFood(s.description));
          item.append(b, el('small', ' ' + num(s.amount_per_100g) + ' ' + s.unit + ' / 100 g · ' + num(s.percent_daily_value_per_100g) + '% ' + L('DV', 'VD') + ' · FDC ' + s.fdc_id));
          list.append(item);
        }
        card.append(list);
      }
      out.append(card);
    }
    if (unknown.length) out.append(el('p', L('Unknown (data missing for at least one food): ', 'Desconocido (faltan datos en al menos un alimento): ') + unknown.join(', '), 'muted'));
    const src = el('a', L('Reference: FDA Daily Values', 'Referencia: Valores Diarios de la FDA'));
    src.href = result.reference.source_url; src.target = '_blank'; src.rel = 'noopener noreferrer';
    out.append(src);
  }

  // ---------- Explorer: nutritionally similar foods ----------
  function currentFdc() {
    const tag = [...($('foodDetail')?.querySelectorAll('.meta-grid span') || [])].map(s => s.textContent).find(t => /^FDC \d+$/.test(t));
    return tag ? Number(tag.slice(4)) : null;
  }

  function addSimilarButton() {
    const detail = $('foodDetail');
    if (!detail || detail.querySelector('[data-similar]') || !currentFdc()) return;
    const box = el('div');
    box.dataset.similar = '1';
    const b = el('button', L('Nutritionally similar foods', 'Alimentos con nutrientes similares'), 'secondary');
    b.type = 'button';
    const status = el('p', null, 'status');
    status.setAttribute('role', 'status');
    const list = el('div');
    b.addEventListener('click', async () => {
      const fdc = currentFdc();
      b.disabled = true; status.textContent = L('Comparing…', 'Comparando…'); list.replaceChildren();
      try {
        const res = await fetch('/api/foods/' + fdc + '/similar', {credentials: 'same-origin', headers: {Accept: 'application/json'}});
        const data = await res.json().catch(() => ({}));
        if (!res.ok) throw new Error(typeof data.detail === 'string' ? data.detail : 'HTTP ' + res.status);
        status.textContent = data.results.length
          ? pick(data.notice)
          : L('No stored foods have enough comparable nutrient data yet.', 'Aún no hay alimentos almacenados con suficientes datos comparables.');
        for (const r of data.results) {
          const item = el('article', null, 'record-card');
          const pickBtn = el('button', r.description, 'secondary');
          pickBtn.type = 'button';
          pickBtn.addEventListener('click', () => searchFood(r.description));
          item.append(pickBtn, el('small', L('Score ', 'Puntuación ') + r.score.toFixed(2) + ' · ' +
            L('nutrients ', 'nutrientes ') + r.nutrient_similarity.toFixed(2) + ' · ' + L('name ', 'nombre ') + r.text_similarity.toFixed(2) +
            ' · FDC ' + r.fdc_id));
          list.append(item);
        }
        if (data.results.length) list.append(el('p', data.method + '. ' + data.adapted_from + '.', 'muted'));
      } catch (error) {
        status.textContent = error.message;
      } finally {
        b.disabled = false;
      }
    });
    box.append(b, status, list);
    detail.append(box);
  }

  function start() {
    buildGapPanel();
    const detail = $('foodDetail');
    if (detail) new MutationObserver(addSimilarButton).observe(detail, {childList: true});
    document.addEventListener('atlas-language-change', () => {
      paintGapPanel();
      document.querySelector('#foodDetail [data-similar]')?.remove();
      addSimilarButton();
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
})();
