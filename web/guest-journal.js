'use strict';
(() => {
  const key = 'nourish-atlas-guest-portions-v1';
  let selectedFood = null;

  function entries() {
    const saved = JSON.parse(localStorage.getItem(key) || '[]');
    if (!Array.isArray(saved)) throw new Error('The saved guest journal could not be read.');
    return saved;
  }

  function totals(rows) {
    const nutrients = new Map();
    for (const row of rows) {
      const seen = new Set();
      for (const nutrient of row.nutrients) {
        const amount = nutrient.amount_per_100g;
        if (amount == null || amount === '' || !Number.isFinite(Number(amount)) || Number(amount) < 0) continue;
        const key = nutrient.nutrient_id + ':' + nutrient.unit;
        if (seen.has(key)) continue;
        seen.add(key);
        if (!nutrients.has(key)) {
          nutrients.set(key, {
            nutrient_id: nutrient.nutrient_id, name: nutrient.name, unit: nutrient.unit,
            measured_total: 0, covered_entries: 0
          });
        }
        const value = nutrients.get(key);
        value.measured_total += Number(nutrient.amount_per_100g) * Number(row.grams) / 100;
        value.covered_entries += 1;
      }
    }
    return Array.from(nutrients.values()).map(nutrient => ({
      ...nutrient,
      missing_entries: rows.length - nutrient.covered_entries,
      coverage: nutrient.covered_entries === rows.length ? 'complete' : 'partial'
    }));
  }

  function energy(rows, day) {
    const priority = [2048, 2047, 1008];
    let total = 0;
    let covered = 0;
    for (const row of rows) {
      const nutrient = priority.map(id => row.nutrients.find(n => n.nutrient_id === id && n.unit.toLowerCase() === 'kcal' && n.amount_per_100g != null && n.amount_per_100g !== '' && Number.isFinite(Number(n.amount_per_100g)) && Number(n.amount_per_100g) >= 0)).find(Boolean);
      if (nutrient) {
        total += Number(nutrient.amount_per_100g) * Number(row.grams) / 100;
        covered += 1;
      }
    }
    return {date: day, measured_kcal: covered ? String(total) : null,
      covered_entries: covered, missing_entries: rows.length - covered, entry_count: rows.length};
  }

  async function request(path, options) {
    const url = new URL(path, location.origin);
    const saved = entries();
    if (options.method === 'POST') {
      const body = JSON.parse(options.body);
      const grams = Number(body.grams);
      const date = new Date(body.eaten_on + 'T12:00:00');
      const latest = new Date();
      latest.setDate(latest.getDate() + 1);
      if (url.pathname !== '/api/intake' || !selectedFood || body.snapshot_id !== selectedFood.snapshot_id) {
        throw new Error('Select a food in Explore Foods first. / Primero seleccione un alimento.');
      }
      if (!Number.isFinite(grams) || grams <= 0 || grams > 5000 || !/^\d{4}-\d{2}-\d{2}$/.test(body.eaten_on) || !Number.isFinite(date.getTime()) || `${date.getFullYear()}-${String(date.getMonth()+1).padStart(2,'0')}-${String(date.getDate()).padStart(2,'0')}` !== body.eaten_on || date > latest) {
        throw new Error('Check the portion and date. / Revise la porción y la fecha.');
      }
      const entry = {id: crypto.randomUUID(), snapshot_id: body.snapshot_id,
        grams: String(grams), day: body.eaten_on, description: selectedFood.description,
        fdc_id: selectedFood.fdc_id, payload_sha256: selectedFood.payload_sha256,
        fetched_at: selectedFood.fetched_at, source: selectedFood.source, nutrients: selectedFood.nutrients};
      saved.push(entry);
      localStorage.setItem(key, JSON.stringify(saved));
      return entry;
    }
    const day = url.searchParams.get('day');
    const rows = saved.filter(row => !day || row.day === day);
    if (url.pathname === '/api/intake') return rows.slice(-200).reverse();
    if (url.pathname === '/api/intake/energy') return energy(rows, day);
    const nutrients = totals(rows);
    return {date: day, entry_count: rows.length, nutrients,
      status: rows.length === 0 ? 'no_entries' : !nutrients.length || nutrients.some(n => n.coverage === 'partial') ? 'partial' : 'complete'};
  }

  window.atlasGuestJournal = {
    request,
    select(food) { selectedFood = food; },
    exportForRegistration() {
      return entries().map(row => ({snapshot_id: row.snapshot_id, grams: row.grams, eaten_on: row.day}));
    },
    clearAfterTransfer() { localStorage.removeItem(key); }
  };
})();
