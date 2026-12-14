'use strict';

const byId = id => document.getElementById(id);
const journal = window.atlasLocalJournal;
const languageKey = 'nourish-atlas.community.v1.language';
const date = byId('guest-date');
const notes = byId('guest-meals');
const journalStatus = byId('guest-journal-status');
const question = byId('guest-question');
const answer = byId('guest-answer');
const answerLink = byId('guest-answer-link');
const ask = byId('guest-ask');
let language = 'en';
let installer;
const tr = (en, es) => language === 'es' ? es : en;
const topics = {
  food: [/food bank|pantry|free food|meal delivery|meals on wheels|alimento gratis|banco de alimentos|despensa|ayuda alimentaria|entrega de comida/, '/static/community.html#pantry', 'Find food banks, meal delivery and pantry resources.', 'Encuentre bancos de alimentos, entrega de comidas y despensas.', 'Food assistance', 'Ayuda alimentaria'],
  journal: [/journal|diary|record.*(eat|food)|log.*(eat|food)|diario|anot.*(com|alimento)|registr.*(com|alimento)/, '#guest-journal', 'Open the guest food journal and choose a date.', 'Abra el diario de visitante y elija una fecha.', 'Food journal', 'Diario de alimentos'],
  meals: [/meal prep|meal plan|recipe|plan.*(meals|eat)|planif|prepar.*comida|receta/, '/static/community.html#daily', 'Open the meal planner to plan meals on this device.', 'Abra el planificador para organizar comidas en este dispositivo.', 'Meal planner', 'Planificador de comidas'],
  fluid: [/water|fluid|hydrat|agua|liquid|hidrat/, '/static/community.html#fluid', 'Open the fluid log and heat-safety resources.', 'Abra el registro de líquidos y la información sobre el calor.', 'Fluid log', 'Registro de líquidos'],
  install: [/install|download.*app|home screen|dock|instal|descarg.*app|pantalla/, '#install', 'Open the install steps and pick your device.', 'Abra los pasos de instalación y elija su dispositivo.', 'Install steps', 'Pasos de instalación'],
  account: [/account|sign.?up|register|invitation|sign.?in|cuenta|registr|invitaci|iniciar sesi/, '#guest-account', 'Using guest tools is optional and registration uses an invitation.', 'Puede usar las herramientas de visitante. El registro requiere una invitación.', 'Account options', 'Opciones de cuenta'],
  community: [/calendar|dance|walking|garden|rehab|gym|calendario|danza|caminata|huerto|rehab/, '/static/community.html', 'Open the community hub to find activities and teaching resources.', 'Abra el centro comunitario para encontrar actividades y recursos educativos.', 'Community hub', 'Centro comunitario'],
  other: [null, '#guest-tools', 'I can help you find a tool in Nourish Atlas. Try asking about meals, the food journal, or food assistance.', 'Puedo ayudarle a encontrar herramientas de Nourish Atlas. Pregunte sobre comidas, el diario o la ayuda alimentaria.', 'Browse guest tools', 'Explorar herramientas'],
};

function read(key, fallback) {
  try {
    return JSON.parse(localStorage.getItem(key)) ?? fallback;
  } catch {
    return fallback;
  }
}

function storageMessage() {
  return tr('This browser could not save your notes. Reload if another Atlas tab is open.', 'Este navegador no pudo guardar sus notas. Recargue si hay otra pestaña de Atlas abierta.');
}

const journalForm = byId('guest-journal-form');
const profileForm = byId('device-profile-form');
const profileStatus = byId('profile-status');
const passphrase = byId('profile-passphrase');
const confirmation = byId('profile-confirm');
const profileSubmit = byId('profile-submit');
const lockButton = byId('profile-lock');

function showDay() {
  const {mode, days} = journal.state();
  journalForm.hidden = !days;
  notes.value = days?.[date.value] ?? '';
  journalStatus.textContent = '';
  profileForm.hidden = !['guest', 'locked'].includes(mode) || !globalThis.crypto?.subtle;
  lockButton.hidden = mode !== 'open';
  byId('profile-open-info').hidden = mode !== 'open';
  byId('profile-create-hint').hidden = mode !== 'guest';
  byId('profile-confirm-row').hidden = mode !== 'guest';
  byId('profile-create-label').hidden = mode !== 'guest';
  byId('profile-open-label').hidden = mode !== 'locked';
  confirmation.required = mode === 'guest';
  if (mode === 'unavailable' || !globalThis.crypto?.subtle) {
    profileStatus.textContent = tr('Private profile storage is unavailable in this browser.', 'Este navegador no puede abrir el perfil privado.');
  }
}

profileForm.addEventListener('submit', async event => {
  event.preventDefault();
  if (profileSubmit.disabled) return;
  const current = journal.state();
  const create = current.mode === 'guest';
  if (create && notes.value.trim() !== (current.days[date.value] ?? '')) {
    profileStatus.textContent = tr('Save this day before creating your profile.', 'Guarde este día antes de crear su perfil.');
    return;
  }
  if (create && (passphrase.value.trim().length < 12 || passphrase.value !== confirmation.value)) {
    profileStatus.textContent = tr('Use at least 12 characters and make both entries match.', 'Use al menos 12 caracteres y verifique que las dos frases coincidan.');
    return;
  }
  profileSubmit.disabled = true;
  profileStatus.textContent = tr('Please wait…', 'Espere un momento…');
  try {
    const phrase = passphrase.value;
    profileForm.reset();
    await (create ? journal.create(phrase) : journal.unlock(phrase));
    profileStatus.textContent = create
      ? tr('Private profile created. Your saved journal is encrypted.', 'Perfil privado creado. Se cifró el diario guardado.')
      : tr('Journal unlocked.', 'Diario desbloqueado.');
    showDay();
    date.focus();
  } catch {
    profileStatus.textContent = create
      ? tr('Could not create the profile. Saved guest notes were kept.', 'No se pudo crear el perfil. Se conservaron las notas de visitante.')
      : tr('Could not unlock the journal. Check your passphrase.', 'No se pudo desbloquear el diario. Revise su frase de contraseña.');
    showDay();
    passphrase.focus();
  } finally {
    profileSubmit.disabled = false;
  }
});

function showLocked() {
  profileForm.reset();
  showDay();
  profileStatus.textContent = journal.state().mode === 'locked'
    ? tr('Journal locked.', 'Diario bloqueado.') : '';
}

lockButton.addEventListener('click', () => {
  journal.lock();
  showLocked();
  passphrase.focus();
});
window.addEventListener('atlas-profile-lock', showLocked);

function localizedLink(path) {
  if (!path.startsWith('/static/community.html')) return path;
  const url = new URL(path, location.origin);
  url.searchParams.set('lang', window.atlasLanguage?.current() ?? language);
  return url.pathname + url.search + url.hash;
}

function setLanguage(value) {
  language = value === 'es' ? 'es' : 'en';
  document.documentElement.lang = language;
  for (const element of document.querySelectorAll('main [lang="en"], main [lang="es"]')) element.hidden = element.lang !== language;
  for (const button of document.querySelectorAll('[data-language]')) {
    button.setAttribute('aria-pressed', String(button.dataset.language === language));
  }
  for (const link of document.querySelectorAll('[data-guest-link]')) link.href = localizedLink(link.pathname + link.hash);
  answer.textContent = '';
  answerLink.hidden = true;
  document.querySelector('[data-read-target="#guest-answer"]').hidden = true;
  journalStatus.textContent = '';
  profileStatus.textContent = '';
  try { localStorage.setItem(languageKey, JSON.stringify(language)); } catch {}
}

document.addEventListener('atlas-language-change', () => setLanguage(window.atlasLanguage.base()));

const now = new Date();
date.value = [now.getFullYear(), String(now.getMonth() + 1).padStart(2, '0'), String(now.getDate()).padStart(2, '0')].join('-');
date.addEventListener('change', showDay);
async function saveNotes(days, message) {
  try {
    await journal.save(days);
    journalStatus.textContent = message;
  } catch {
    if (!journal.state().days) showLocked();
    else journalStatus.textContent = storageMessage();
  }
}

journalForm.addEventListener('submit', async event => {
  event.preventDefault();
  const days = journal.state().days;
  if (!days) { showLocked(); return; }
  if (!notes.value.trim()) {
    journalStatus.textContent = tr('Write a note before saving.', 'Escriba una nota antes de guardarla.');
    return;
  }
  days[date.value] = notes.value.trim();
  const saved = tr('Saved on this device.', 'Guardado en este dispositivo.');
  await saveNotes(days, window.atlasLanguage?.text('saved', saved) ?? saved);
});

byId('guest-delete').addEventListener('click', async () => {
  const days = journal.state().days;
  if (!days) { showLocked(); return; }
  if (!Object.hasOwn(days, date.value)) {
    journalStatus.textContent = tr('This day has no saved entry.', 'Este día no tiene un registro guardado.');
    return;
  }
  const day = date.value;
  delete days[day];
  try {
    await journal.save(days);
    if (date.value === day) notes.value = '';
    journalStatus.textContent = tr('Saved day deleted.', 'Día guardado borrado.');
  } catch {
    if (!journal.state().days) showLocked();
    else journalStatus.textContent = storageMessage();
  }
});

byId('guest-export').addEventListener('click', () => {
  const state = journal.state();
  if (!state.days) { showLocked(); return; }
  const days = Object.entries(state.days).sort(([a], [b]) => a.localeCompare(b));
  if (!days.length) {
    journalStatus.textContent = tr('Save an entry before downloading.', 'Guarde un registro antes de descargar.');
    return;
  }
  if (state.mode === 'open' && !window.confirm(tr('Download a readable copy without encryption?', '¿Descargar una copia legible sin cifrar?'))) return;
  const content = days.map(([day, entry]) => day + '\n' + entry).join('\n\n');
  const url = URL.createObjectURL(new Blob([content], {type: 'text/plain;charset=utf-8'}));
  const download = document.createElement('a');
  download.href = url;
  download.download = 'nourish-atlas-journal.txt';
  document.body.append(download);
  download.click();
  download.remove();
  setTimeout(() => URL.revokeObjectURL(url), 30000);
});

function lookupTopic(value) {
  const normalized = value.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase();
  return Object.keys(topics).find(key => topics[key][0]?.test(normalized)) ?? 'other';
}

async function aiTopic(value) {
  const model = globalThis.LanguageModel;
  if (!model) return null;
  const options = {
    expectedInputs: [{type: 'text', languages: ['en', 'es']}],
    expectedOutputs: [{type: 'text', languages: ['en']}],
  };
  let session;
  const control = new AbortController();
  const timeout = setTimeout(() => control.abort(), 8000);
  try {
    if (await model.availability(options) !== 'available') return null;
    session = await model.create({...options, signal: control.signal});
    const prompt = 'Classify this question about navigating Nourish Atlas. food = food aid; journal = food diary; meals = meal planning; fluid = water log; install = installation; account = account; community = local activities; other = anything else. Return the category only. Question: ' + value;
    const result = await session.prompt(prompt, {signal: control.signal, responseConstraint: {type: 'string', enum: Object.keys(topics)}});
    const key = JSON.parse(result);
    return Object.hasOwn(topics, key) ? key : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timeout);
    session?.destroy();
  }
}

byId('guest-help-form').addEventListener('submit', async event => {
  event.preventDefault();
  const value = question.value.trim();
  if (!value || ask.disabled) return;
  const startingLanguage = language;
  ask.disabled = true;
  answer.textContent = tr('Looking for a resource…', 'Buscando un recurso…');
  answerLink.hidden = true;
  const readButton = document.querySelector('[data-read-target="#guest-answer"]');
  readButton.hidden = true;
  try {
    const match = lookupTopic(value);
    const key = match === 'other' ? await aiTopic(value) ?? match : match;
    if (startingLanguage !== language) return;
    const [, path, en, es, labelEn, labelEs] = topics[key];
    answer.textContent = tr(en, es);
    answerLink.href = localizedLink(path);
    answerLink.textContent = tr(labelEn, labelEs);
    answerLink.hidden = false;
    readButton.hidden = false;
  } finally {
    ask.disabled = false;
  }
});

window.addEventListener('beforeinstallprompt', event => {
  event.preventDefault();
  installer = event;
  byId('guest-install').hidden = false;
});
byId('guest-install').addEventListener('click', async () => {
  const prompt = installer;
  installer = undefined;
  byId('guest-install').hidden = true;
  try { await prompt?.prompt(); } catch {}
});
window.addEventListener('appinstalled', () => {
  installer = undefined;
  byId('guest-install').hidden = true;
});
if ('serviceWorker' in navigator) navigator.serviceWorker.register('/static/nourish-guest-sw.js').catch(() => {});
setLanguage(window.atlasLanguage?.base() ?? read(languageKey, 'en'));
showDay();
