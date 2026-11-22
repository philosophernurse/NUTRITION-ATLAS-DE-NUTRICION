'use strict';

(() => {
  const byId = id => document.getElementById(id);
  const tr = (en, es) => document.documentElement.lang === 'es' ? es : en;
  const ui = (key, en, es) => window.atlasLanguage?.text(key, tr(en, es)) ?? tr(en, es);
  const message = (id, en, es) => { byId(id).textContent = tr(en, es); };
  const form = byId('meal');
  const day = byId('day');
  const food = byId('food');
  const fdc = byId('fdc');
  const amount = byId('amount');
  const unit = byId('unit');
  const canvas = byId('scale-image');
  const fields = ['food', 'prep', 'fdc', 'scale', 'length', 'width', 'depth', 'density', 'fraction'];
  const draft = {photos: {}, source: null, estimate: null, entry: null, reference: false, deviceDepth: false};
  const imageJobs = new Map();
  const photoReads = new WeakMap();
  const channel = typeof BroadcastChannel === 'function' ? new BroadcastChannel('nourish-atlas.photo-diary') : null;
  const ounce = 28.349523125;
  const validNumber = (number, min, max) => Number.isFinite(number) && number >= min && number <= max;
  const idPattern = /^[1-9]\d{0,9}$/;
  let formVersion = 0;
  let renderRequest = 0;
  let sourceRequest = 0;
  let saving = false;
  let suggesting = false;
  let loadingSource = false;
  let points = [];
  let suggestedFoods = [];
  const date = new Date();
  const today = [date.getFullYear(), date.getMonth() + 1, date.getDate()].map((n, i) => String(n).padStart(i ? 2 : 4, '0')).join('-');
  const query = new URLSearchParams(location.search);
  day.value = query.get('day') || today;
  if (!day.value) day.value = today;
  const format = number => new Intl.NumberFormat(window.atlasLanguage?.current() || document.documentElement.lang, {maximumFractionDigits: 3}).format(number);

  const openDatabase = new Promise((resolve, reject) => {
    const request = indexedDB.open('nourish-atlas.photo-diary', 1);
    request.onupgradeneeded = () => request.result.createObjectStore('entries', {keyPath: 'id'}).createIndex('day', 'day');
    request.onsuccess = () => resolve(request.result);
    request.onerror = () => reject(request.error);
  });

  async function entriesFor(dateValue) {
    const db = await openDatabase;
    return new Promise((resolve, reject) => {
      const request = db.transaction('entries').objectStore('entries').index('day').getAll(dateValue);
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }

  async function writeEntry(previous, replacement) {
    const db = await openDatabase;
    await new Promise((resolve, reject) => {
      const tx = db.transaction('entries', 'readwrite');
      const store = tx.objectStore('entries');
      tx.oncomplete = resolve;
      tx.onabort = () => reject(tx.error || Error('Entry changed'));
      if (!previous) {
        store.add(replacement);
        return;
      }
      const request = store.get(previous.id);
      request.onsuccess = () => {
        if (request.result?.revision !== previous.revision) tx.abort();
        else if (replacement) store.put(replacement);
        else store.delete(previous.id);
      };
    });
    channel?.postMessage(replacement?.day ?? previous.day);
  }

  function showImage(img, blob) {
    photoReads.delete(img);
    img.removeAttribute('src');
    img.hidden = true;
    if (!blob) return;
    const reader = new FileReader();
    photoReads.set(img, reader);
    reader.onload = () => {
      if (photoReads.get(img) !== reader) return;
      img.src = reader.result;
      img.hidden = false;
    };
    reader.readAsDataURL(blob);
  }

  function loadImage(file) {
    return new Promise((resolve, reject) => {
      const reader = new FileReader();
      reader.onerror = () => reject(reader.error);
      reader.onload = () => {
        const image = new Image();
        image.onload = () => resolve(image);
        image.onerror = reject;
        image.src = reader.result;
      };
      reader.readAsDataURL(file);
    });
  }

  async function sanitizeImage(file) {
    if ((file.type && !file.type.startsWith('image/')) || file.size > 30 * 1024 * 1024) throw Error('Unsupported image');
    const bitmap = typeof createImageBitmap === 'function'
      ? await createImageBitmap(file).catch(() => loadImage(file)) : await loadImage(file);
    try {
      const ratio = Math.min(1, 1400 / Math.max(bitmap.width, bitmap.height));
      const output = document.createElement('canvas');
      output.width = Math.max(1, Math.round(bitmap.width * ratio));
      output.height = Math.max(1, Math.round(bitmap.height * ratio));
      const ctx = output.getContext('2d');
      ctx.fillStyle = '#fff';
      ctx.fillRect(0, 0, output.width, output.height);
      ctx.drawImage(bitmap, 0, 0, output.width, output.height);
      return await new Promise((resolve, reject) => output.toBlob(blob => {
        if (blob) resolve(blob);
        else reject(Error('Image encoding failed'));
      }, 'image/jpeg', 0.85));
    } finally {
      bitmap.close?.();
    }
  }

  function updateButtons() {
    byId('suggestion-controls').hidden = !globalThis.LanguageModel;
    byId('suggest').disabled = !draft.photos.primary || suggesting;
    byId('reuse-photo-row').hidden = !draft.photos.primary || !!draft.entry;
    byId('calibrate').disabled = !draft.photos.primary;
    byId('match').disabled = loadingSource;
    byId('save').disabled = saving || loadingSource || imageJobs.size > 0;
  }

  function invalidateEstimate(clearAmount = true) {
    if (!draft.estimate) return;
    if (clearAmount && unit.value === 'g' && Number(amount.value) === draft.estimate.grams) amount.value = '';
    draft.estimate = null;
    byId('estimate-status').textContent = '';
    showMethod();
  }

  function clearReference() {
    if (draft.reference) {
      byId('length').value = '';
      byId('width').value = '';
    }
    draft.reference = false;
    points = [];
    byId('marks').hidden = true;
    byId('scale-status').textContent = '';
  }

  for (const [id, key] of [['camera', 'primary'], ['upload', 'primary'], ['second', 'second']]) {
    byId(id).addEventListener('change', async event => {
      const file = event.target.files[0];
      event.target.value = '';
      if (!file) return;
      const job = Symbol();
      imageJobs.set(key, job);
      updateButtons();
      try {
        const photo = await sanitizeImage(file);
        if (imageJobs.get(key) !== job) return;
        draft.photos[key] = photo;
        if (key === 'primary') {
          clearReference();
          invalidateEstimate();
          suggestedFoods = [];
          renderSuggestions();
        }
        showImage(byId(key === 'primary' ? 'preview' : 'second-preview'), photo);
        message('status', 'Photo ready. Confirm the food and amount you ate.', 'Foto lista. Confirme el alimento y la cantidad que comió.');
      } catch {
        if (imageJobs.get(key) === job) message('status', 'Could not read this image. Try a JPEG or PNG under 30 MB.', 'No se pudo leer la imagen. Pruebe un archivo JPEG o PNG de menos de 30 MB.');
      } finally {
        if (imageJobs.get(key) === job) imageJobs.delete(key);
        updateButtons();
      }
    });
  }

  byId('suggest').addEventListener('click', async () => {
    const photo = draft.photos.primary;
    if (!photo || suggesting) return;
    suggesting = true;
    updateButtons();
    const version = formVersion;
    const lang = document.documentElement.lang;
    const model = globalThis.LanguageModel;
    const options = {expectedInputs: [{type: 'text'}, {type: 'image'}], expectedOutputs: [{type: 'text', languages: [lang]}]};
    const controller = new AbortController();
    const timeout = setTimeout(() => controller.abort(), 10000);
    let session;
    try {
      if (await model.availability(options) !== 'available') throw Error('Unavailable');
      session = await model.create({...options, signal: controller.signal});
      const result = await session.prompt([{role: 'user', content: [
        {type: 'text', value: 'Name the clearly visible foods in this photo in ' + (lang === 'es' ? 'Spanish' : 'English') + '. Return a JSON array of up to five short names, or an empty array if unclear. Avoid guessing ingredients or quantities.'},
        {type: 'image', value: photo},
      ]}], {signal: controller.signal, responseConstraint: {type: 'array', maxItems: 5, items: {type: 'string', maxLength: 80}}});
      if (draft.photos.primary !== photo || version !== formVersion || lang !== document.documentElement.lang) return;
      const names = JSON.parse(result);
      const visible = Array.isArray(names) ? [...new Set(names.filter(name => typeof name === 'string' && name.trim()))].slice(0, 5) : [];
      if (!visible.length) throw Error('No foods');
      suggestedFoods = visible;
      renderSuggestions();
      message('status', 'Select a suggestion, then correct it as needed. Save each food separately.', 'Elija una sugerencia y corríjala según sea necesario. Guarde cada alimento por separado.');
    } catch {
      if (draft.photos.primary === photo && version === formVersion) message('status', 'Suggestions are unavailable or the food is unclear. Enter the food by hand.', 'Las sugerencias no están disponibles o el alimento no se distingue. Escríbalo manualmente.');
    } finally {
      clearTimeout(timeout);
      session?.destroy();
      suggesting = false;
      updateButtons();
    }
  });

  function renderSuggestions() {
    const list = byId('suggestions');
    list.replaceChildren();
    for (const name of suggestedFoods) {
      addButton(list, name.slice(0, 80), () => {
        food.value = name.slice(0, 80);
        clearSource();
        invalidateEstimate();
        food.focus();
      });
    }
  }

  function drawMarks() {
    const ctx = canvas.getContext('2d');
    ctx.drawImage(byId('preview'), 0, 0, canvas.width, canvas.height);
    ctx.fillStyle = '#ffe573';
    ctx.strokeStyle = '#143d37';
    ctx.lineWidth = 2;
    for (const [x, y] of points) {
      ctx.beginPath();
      ctx.arc(x, y, 5, 0, 2 * Math.PI);
      ctx.fill();
      ctx.stroke();
    }
  }

  byId('calibrate').addEventListener('click', () => {
    const photo = byId('preview');
    if (!photo.naturalWidth || !validNumber(Number(byId('scale').value), 0.1, 1000)) {
      message('scale-status', 'Load a photo and enter the reference width first.', 'Primero cargue una foto e ingrese el ancho de referencia.');
      return;
    }
    clearReference();
    invalidateEstimate();
    canvas.width = Math.min(650, photo.naturalWidth);
    canvas.height = Math.max(1, Math.round(canvas.width * photo.naturalHeight / photo.naturalWidth));
    byId('marks').hidden = false;
    drawMarks();
    message('scale-status', 'Select the two ends of the reference first.', 'Marque primero los dos extremos de la referencia.');
  });

  canvas.addEventListener('click', event => {
    if (points.length >= 6) return;
    const bounds = canvas.getBoundingClientRect();
    points.push([(event.clientX - bounds.left) / bounds.width * canvas.width, (event.clientY - bounds.top) / bounds.height * canvas.height]);
    drawMarks();
    if (points.length === 2) message('scale-status', 'Now mark both ends of the food length.', 'Ahora marque ambos extremos del largo del alimento.');
    if (points.length === 4) message('scale-status', 'Now mark both ends of the food width.', 'Ahora marque ambos extremos del ancho del alimento.');
    if (points.length !== 6) return;
    const distance = i => Math.hypot(points[i][0] - points[i + 1][0], points[i][1] - points[i + 1][1]);
    const reference = Number(byId('scale').value);
    if (!validNumber(reference, 0.1, 1000) || [0, 2, 4].some(i => distance(i) < 3)) {
      message('scale-status', 'The points are too close or the reference is missing. Mark the points again or enter dimensions.', 'Los puntos están demasiado juntos o falta la referencia. Marque los puntos de nuevo o ingrese las dimensiones.');
      return;
    }
    byId('length').value = (distance(2) * reference / distance(0)).toFixed(2);
    byId('width').value = (distance(4) * reference / distance(0)).toFixed(2);
    draft.reference = true;
    message('scale-status', 'Review the estimated length and width, then enter the height.', 'Revise el largo y el ancho estimados e ingrese la altura.');
  });

  for (const id of ['scale', 'length', 'width', 'depth', 'density', 'fraction']) {
    byId(id).addEventListener('input', () => {
      invalidateEstimate();
      if (id === 'scale') clearReference();
      if (id === 'depth') draft.deviceDepth = false;
    });
  }
  amount.addEventListener('input', () => invalidateEstimate(false));
  unit.addEventListener('change', () => {
    if (draft.estimate) {
      amount.value = '';
      invalidateEstimate(false);
    }
  });
  document.addEventListener('atlas-depth-height', event => {
    if (!validNumber(event.detail, 0.5, 35)) return;
    invalidateEstimate();
    byId('depth').value = event.detail;
    draft.deviceDepth = true;
  });

  const methodLabel = method => {
    if (method === 'depth-assisted') return tr('Depth-assisted estimate', 'Estimación con cámara de profundidad');
    if (method === 'photo-reference') return tr('Photo-reference estimate', 'Estimación con referencia fotográfica');
    if (method === 'dimensions') return tr('Estimate from dimensions', 'Estimación a partir de dimensiones');
    if (method === 'legacy-estimate') return tr('Portion estimate', 'Estimación de porción');
    return tr('Manually confirmed', 'Confirmación manual');
  };
  function showMethod() {
    byId('portion-method').textContent = draft.estimate ? methodLabel(draft.estimate.method ?? 'legacy-estimate') : '';
  }

  byId('estimate').addEventListener('click', () => {
    const [length, width, height, density, fraction] = ['length', 'width', 'depth', 'density', 'fraction'].map(id => Number(byId(id).value));
    const grams = Math.round(Math.PI / 6 * length * width * height * density * fraction) / 100;
    if (![length, width, height].every(n => validNumber(n, 0.1, 1000))
      || !validNumber(density, 0.01, 10) || !validNumber(fraction, 0.1, 100)
      || !validNumber(grams, 0.1, 100000)) {
      message('estimate-status', 'Enter usable dimensions, a food-specific density and the percentage eaten, or enter the amount by hand.', 'Ingrese dimensiones válidas, una densidad específica y el porcentaje consumido, o escriba la cantidad manualmente.');
      return;
    }
    const method = draft.deviceDepth ? 'depth-assisted' : draft.reference ? 'photo-reference' : 'dimensions';
    unit.value = 'g';
    amount.value = grams;
    draft.estimate = {length, width, height, density, fraction, grams, method};
    showMethod();
    message('estimate-status', 'Estimated amount entered below. Confirm or correct it before saving.', 'La cantidad estimada aparece abajo. Confírmela o corríjala antes de guardar.');
    amount.focus();
  });

  function updateSourceLink() {
    byId('fdc-link').href = idPattern.test(fdc.value)
      ? 'https://fdc.nal.usda.gov/food-details/' + fdc.value + '/nutrients'
      : 'https://fdc.nal.usda.gov/food-search/';
  }

  function clearSource() {
    sourceRequest++;
    loadingSource = false;
    draft.source = null;
    byId('match-status').textContent = '';
    updateButtons();
  }

  food.addEventListener('input', () => {
    clearSource();
    invalidateEstimate();
  });
  fdc.addEventListener('input', () => {
    clearSource();
    updateSourceLink();
  });
  byId('source-options').addEventListener('toggle', () => {
    if (!byId('food-search').value) byId('food-search').value = food.value;
  });

  async function api(path, options) {
    const response = await fetch(path, {cache: 'no-store', credentials: 'same-origin', ...options});
    if (!response.ok) throw Object.assign(Error('Food source unavailable'), {status: response.status});
    return response.json();
  }

  async function findFoods() {
    const needle = byId('food-search').value.trim();
    const results = byId('food-search-results');
    const button = byId('find-food');
    if (!needle || button.disabled) return;
    const version = formVersion;
    button.disabled = true;
    results.replaceChildren();
    byId('food-search-status').textContent = ui('loading', 'Searching…', 'Buscando…');
    try {
      const found = await api('/api/foods/search?q=' + encodeURIComponent(needle));
      if (version !== formVersion || needle !== byId('food-search').value.trim()) return;
      for (const row of (found.results ?? []).slice(0, 15)) {
        const id = String(row.fdc_id);
        if (!idPattern.test(id) || typeof row.description !== 'string') continue;
        const item = document.createElement('li');
        addButton(item, row.description + ' · FDC ' + id, () => {
          clearSource();
          invalidateEstimate();
          food.value = row.description.slice(0, 160);
          fdc.value = id;
          updateSourceLink();
          loadSource();
        });
        results.append(item);
      }
      byId('food-search-status').textContent = results.children.length ? '' : ui('noResults', 'No matching foods found.', 'No se encontraron alimentos.');
    } catch (error) {
      if (version !== formVersion) return;
      byId('food-search-status').textContent = error.status === 401
        ? ui('searchSignIn', 'Sign in to search in Atlas, or search on the USDA website below.', 'Inicie sesión para buscar en Atlas, o use el sitio del USDA abajo.')
        : ui('searchError', 'FoodData Central is unavailable here. Use the USDA website below.', 'FoodData Central no está disponible aquí. Use el sitio del USDA abajo.');
    } finally {
      button.disabled = false;
    }
  }
  byId('find-food').addEventListener('click', findFoods);
  byId('food-search').addEventListener('keydown', event => {
    if (event.key !== 'Enter') return;
    event.preventDefault();
    findFoods();
  });
  byId('food-search').addEventListener('input', () => {
    byId('food-search-status').textContent = '';
    byId('food-search-results').replaceChildren();
  });

  async function loadSource() {
    const id = fdc.value.trim();
    if (!idPattern.test(id)) {
      message('match-status', 'Find the exact food in FoodData Central and enter its ID.', 'Busque el alimento exacto en FoodData Central e ingrese su ID.');
      return;
    }
    const request = ++sourceRequest;
    loadingSource = true;
    updateButtons();
    message('match-status', 'Loading the USDA record…', 'Cargando el registro del USDA…');
    try {
      const path = '/api/foods/' + id;
      const result = await api(path).catch(async error => {
        if (error.status !== 404 || request !== sourceRequest) throw error;
        const me = await api('/api/auth/me');
        if (!me.csrf || request !== sourceRequest) throw error;
        const snapshot = await api(path + '/sync', {method: 'POST', headers: {'X-CSRF-Token': me.csrf}});
        const data = await api(path);
        if (snapshot.snapshot_id !== data.snapshot_id) throw Error('Food snapshot changed');
        return data;
      });
      if (request !== sourceRequest || fdc.value !== id) return;
      if (String(result.fdc_id) !== id || !result.snapshot_id || !Array.isArray(result.nutrients) || typeof result.description !== 'string') throw Error('Invalid snapshot');
      const nutrients = result.nutrients.filter(n => n.amount_per_100g != null && n.amount_per_100g !== '' && validNumber(Number(n.amount_per_100g), 0, 1e9) && typeof n.name === 'string' && typeof n.unit === 'string');
      draft.source = {id, snapshot: result.snapshot_id, description: result.description, nutrients};
      if (!food.value.trim()) food.value = result.description.slice(0, 160);
      message('match-status', 'USDA record loaded. Confirm the food and preparation before saving. Add oil, dressing, or sauces as separate entries to include their nutrients.',
        'Registro del USDA cargado. Confirme el alimento y su preparación antes de guardar. Registre el aceite, aderezo o salsas por separado para incluir sus nutrientes.');
      byId('match-status').append(' · ', result.description);
    } catch {
      if (request === sourceRequest) {
        draft.source = null;
        message('match-status', 'This record could not be loaded. Sign in to match its nutrients, or save the ID with nutrient values unknown.',
          'No se pudo cargar el registro. Inicie sesión para asociar sus nutrientes o guarde el ID con los valores nutricionales desconocidos.');
      }
    } finally {
      if (request === sourceRequest) loadingSource = false;
      updateButtons();
    }
  }
  byId('match').addEventListener('click', loadSource);

  function resetForm(entry = null, reusePhotos = false) {
    formVersion++;
    clearSource();
    form.reset();
    draft.entry = entry;
    draft.estimate = entry?.estimate || null;
    draft.source = entry?.source || null;
    if (!reusePhotos) {
      draft.photos = {...entry?.photos};
      suggestedFoods = [];
    }
    draft.reference = draft.estimate?.method === 'photo-reference';
    draft.deviceDepth = draft.estimate?.method === 'depth-assisted';
    points = [];
    imageJobs.clear();
    const values = {...entry, ...entry?.estimate, depth: entry?.estimate?.height};
    for (const id of fields) {
      if (values[id] != null) byId(id).value = values[id];
    }
    amount.value = entry?.amount ?? entry?.grams ?? '';
    unit.value = entry?.unit === 'oz' ? 'oz' : 'g';
    for (const id of ['scale-status', 'estimate-status', 'food-search-status', 'food-search-results']) byId(id).replaceChildren();
    if (draft.source) byId('match-status').textContent = draft.source.description;
    byId('marks').hidden = true;
    byId('cancel').hidden = !entry;
    updateSourceLink();
    showMethod();
    renderSuggestions();
    showImage(byId('preview'), draft.photos.primary);
    showImage(byId('second-preview'), draft.photos.second);
    document.dispatchEvent(new Event('atlas-diary-reset'));
    updateButtons();
  }

  function addButton(card, label, action) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = label;
    button.addEventListener('click', action);
    card.append(button);
  }

  async function remove(entry, key) {
    const question = key ? tr('Delete this photo and keep the food entry?', '¿Borrar esta foto y conservar el registro?')
      : tr('Delete this food entry and its photos?', '¿Borrar el registro y sus fotos?');
    if (!confirm(question)) return;
    const photos = {...entry.photos};
    delete photos[key];
    try {
      await writeEntry(entry, key ? {...entry, revision: entry.revision + 1, photos} : null);
      if (draft.entry?.id === entry.id) resetForm();
      await render();
    } catch {
      message('status', 'Could not delete. Reload the diary and try again.', 'No se pudo borrar. Recargue el diario y vuelva a intentarlo.');
    }
  }

  function showEntry(list, entry) {
    const card = document.createElement('article');
    const title = document.createElement('h3');
    const measuredUnit = entry.unit === 'oz' ? 'oz' : 'g';
    title.textContent = entry.food + ' · ' + format(entry.amount ?? entry.grams) + ' ' + measuredUnit;
    const info = document.createElement('p');
    const method = methodLabel(entry.estimate ? entry.estimate.method ?? 'legacy-estimate' : 'manual');
    info.textContent = [method, entry.prep].filter(Boolean).join(' · ');
    if (idPattern.test(entry.fdc ?? '')) {
      const link = document.createElement('a');
      link.href = 'https://fdc.nal.usda.gov/food-details/' + entry.fdc + '/nutrients';
      link.textContent = 'FDC ' + entry.fdc;
      info.append(' · ', link);
    }
    card.append(title, info);
    for (const [key, blob] of Object.entries(entry.photos ?? {})) {
      const img = document.createElement('img');
      img.alt = key === 'primary' ? tr('Meal photo', 'Foto de la comida') : tr('Second meal photo', 'Segunda foto de la comida');
      showImage(img, blob);
      card.append(img);
      const label = key === 'primary' ? tr('Delete meal photo', 'Borrar foto de la comida') : tr('Delete second photo', 'Borrar segunda foto');
      addButton(card, label, () => remove(entry, key));
    }
    addButton(card, ui('edit', 'Edit entry', 'Editar registro'), () => {
      if (saving) return;
      resetForm(entry);
      food.focus();
    });
    addButton(card, ui('delete', 'Delete entry', 'Borrar registro'), () => remove(entry));
    list.append(card);
  }

  function energyPriority(nutrient) {
    if (nutrient.unit.toLowerCase() !== 'kcal') return Infinity;
    const id = Number(nutrient.nutrient_id);
    if (id === 2048 || /atwater specific/i.test(nutrient.name)) return 0;
    if (id === 2047 || /atwater general/i.test(nutrient.name)) return 1;
    if (id === 1008 || nutrient.name.toLowerCase() === 'energy') return 2;
    return Infinity;
  }

  function addTotals(sums, entry) {
    const covered = new Set();
    let energy;
    let priority = Infinity;
    const add = (key, nutrient, nutrientUnit) => {
      if (covered.has(key)) return;
      covered.add(key);
      const sum = sums.get(key) || {name: nutrient.name, unit: nutrientUnit, total: 0, count: 0};
      sum.total += Number(nutrient.amount_per_100g) * entry.grams / 100;
      sum.count++;
      sums.set(key, sum);
    };
    for (const nutrient of entry.source?.nutrients ?? []) {
      const unitLabel = nutrient.unit.toLowerCase();
      const rank = energyPriority(nutrient);
      if (rank < Infinity) {
        if (rank < priority) {
          energy = nutrient;
          priority = rank;
        }
      } else {
        add(nutrient.name.toLowerCase() + '|' + unitLabel, nutrient, unitLabel);
      }
    }
    if (energy) add('energy|kcal', energy, 'kcal');
  }

  async function render() {
    const version = ++renderRequest;
    try {
      const entries = await entriesFor(day.value);
      if (version !== renderRequest) return;
      const list = byId('entries');
      list.querySelectorAll('img').forEach(img => showImage(img, null));
      list.replaceChildren();
      const sums = new Map();
      for (const entry of entries) {
        showEntry(list, entry);
        addTotals(sums, entry);
      }
      const energy = sums.get('energy|kcal');
      const kcal = energy ? format(energy.total) + ' kcal' : tr('Energy unknown', 'Energía desconocida');
      byId('totals').textContent = entries.length ? kcal + ' · ' + (energy?.count || 0) + '/' + entries.length + ' ' + tr('entries with energy data', 'registros con datos de energía') : ui('noEntries', 'No entries for this date.', 'Sin registros para esta fecha.');
      const nutrientTotals = byId('nutrient-totals');
      nutrientTotals.replaceChildren();
      for (const [key, sum] of sums) {
        if (key === 'energy|kcal') continue;
        const item = document.createElement('li');
        item.textContent = sum.name + ' · ' + format(sum.total) + ' ' + sum.unit + ' (' + sum.count + '/' + entries.length + ')';
        nutrientTotals.append(item);
      }
    } catch {
      if (version === renderRequest) message('totals', 'This browser could not open the device diary.', 'Este navegador no pudo abrir el diario del dispositivo.');
    }
  }

  form.addEventListener('submit', async event => {
    event.preventDefault();
    if (byId('save').disabled) return;
    const confirmed = Number(amount.value);
    const grams = unit.value === 'oz' ? confirmed * ounce : confirmed;
    const name = food.value.trim();
    if (!day.value || !name || !validNumber(grams, 0.1, 100000)) {
      message('status', 'Enter a date, food and valid amount eaten.', 'Ingrese una fecha, un alimento y una cantidad válida.');
      return;
    }
    const previous = draft.entry;
    const reusePhotos = !previous && byId('reuse-photo').checked;
    const entry = {
      id: previous?.id || crypto.randomUUID(), revision: (previous?.revision || 0) + 1, day: day.value,
      food: name, prep: byId('prep').value.trim(), amount: confirmed, grams, unit: unit.value, fdc: fdc.value,
      source: draft.source, photos: {...draft.photos},
      estimate: draft.estimate?.grams === grams ? draft.estimate : null,
    };
    const version = formVersion;
    saving = true;
    updateButtons();
    try {
      await writeEntry(previous, entry);
      if (version === formVersion) {
        if (reusePhotos) suggestedFoods = suggestedFoods.filter(item => item.trim().toLowerCase() !== name.toLowerCase());
        resetForm(null, reusePhotos);
        if (reusePhotos) food.focus();
      }
      byId('status').textContent = ui('saved', 'Confirmed entry saved on this device.', 'Registro confirmado guardado en este dispositivo.');
      await render();
    } catch {
      message('status', 'Could not save. Check storage or reload if the entry was edited in another tab.', 'No se pudo guardar. Revise el almacenamiento o recargue si editó el registro en otra pestaña.');
    } finally {
      saving = false;
      updateButtons();
    }
  });

  day.addEventListener('change', () => {
    if (draft.entry) resetForm();
    render();
  });
  byId('cancel').addEventListener('click', () => resetForm());
  channel?.addEventListener('message', event => { if (event.data === day.value) render(); });
  document.addEventListener('atlas-addon-language', () => {
    suggestedFoods = [];
    renderSuggestions();
    showMethod();
    render();
  });
  if (idPattern.test(query.get('fdc') ?? '')) {
    fdc.value = query.get('fdc');
    byId('source-options').open = true;
    updateSourceLink();
  }
  updateButtons();
  render();
})();
