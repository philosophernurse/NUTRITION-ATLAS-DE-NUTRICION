'use strict';
const key = 'nourish-atlas.community.v1.';
const byId = id => document.getElementById(id);
const date = byId('fluid-date');
const input = byId('fluid-in');
const output = byId('fluid-out');
const result = byId('fluid-result');
const photo = byId('food-photo');
const photoFile = byId('photo-file');
const photoStatus = byId('photo-status');
let photoReader;
let language = 'en';
const tr = (en, es) => language === 'es' ? es : en;

function read(name) {
  try {
    return JSON.parse(localStorage.getItem(key + name));
  } catch {
    return null;
  }
}

function write(name, value) {
  try {
    if (value === null) localStorage.removeItem(key + name);
    else localStorage.setItem(key + name, JSON.stringify(value));
    return true;
  } catch {
    return false;
  }
}

function saveMessage(saved) {
  return saved ? tr('Saved on this browser.', 'Guardado en este navegador.')
    : tr('Browser storage is unavailable.', 'El almacenamiento del navegador no está disponible.');
}

function fluidSummary(record) {
  if (!record) return tr('No day saved.', 'No hay registro para este día.');
  const missing = tr('not entered', 'sin dato');
  const display = value => value === null ? missing : value + ' mL';
  const difference = record.intake === null || record.output === null
    ? missing
    : (record.intake - record.output) + ' mL';
  return tr('Recorded intake', 'Ingesta registrada') + ' ' + display(record.intake) +
    ' · ' + tr('Measured output', 'Pérdidas medidas') + ' ' + display(record.output) +
    ' · ' + tr('Recorded difference', 'Diferencia registrada') + ' ' + difference;
}

function showDay() {
  const record = date.value ? read('fluids.' + date.value) : null;
  input.value = record?.intake ?? '';
  output.value = record?.output ?? '';
  result.textContent = fluidSummary(record);
}

function setLanguage(value) {
  language = value === 'es' ? 'es' : 'en';
  document.documentElement.lang = language;
  for (const content of document.querySelectorAll('main [lang="en"], main [lang="es"]')) {
    if (!content.matches('[data-lang]')) content.hidden = content.lang !== language;
  }
  for (const button of document.querySelectorAll('[data-lang]')) {
    button.setAttribute('aria-pressed', String(button.dataset.lang === language));
  }
  for (const note of document.querySelectorAll('[data-notes] output')) note.textContent = '';
  result.textContent = fluidSummary(date.value ? read('fluids.' + date.value) : null);
  photoStatus.textContent = '';
  write('language', language);
}

document.addEventListener('atlas-language-change', () => setLanguage(window.atlasLanguage.base()));

for (const form of document.querySelectorAll('[data-notes]')) {
  const field = form.querySelector('textarea');
  const status = form.querySelector('output');
  const name = form.dataset.notes;
  field.value = read(name) ?? '';
  form.addEventListener('submit', event => {
    event.preventDefault();
    status.textContent = saveMessage(write(name, field.value));
  });
  form.querySelector('[data-clear]').addEventListener('click', () => {
    const saved = write(name, null);
    if (saved) field.value = '';
    status.textContent = saved ? tr('Cleared.', 'Borrado.') : saveMessage(false);
  });
}

const today = new Date();
date.value = [
  today.getFullYear(),
  String(today.getMonth() + 1).padStart(2, '0'),
  String(today.getDate()).padStart(2, '0'),
].join('-');
date.addEventListener('change', showDay);

byId('fluid-form').addEventListener('submit', event => {
  event.preventDefault();
  const record = {
    intake: input.value === '' ? null : input.valueAsNumber,
    output: output.value === '' ? null : output.valueAsNumber,
  };
  if (record.intake === null && record.output === null) {
    result.textContent = tr('Enter at least one total.', 'Ingrese al menos un total.');
    return;
  }
  result.textContent = write('fluids.' + date.value, record)
    ? fluidSummary(record)
    : saveMessage(false);
});

byId('clear-fluid').addEventListener('click', () => {
  if (!date.value) return;
  if (write('fluids.' + date.value, null)) showDay();
  else result.textContent = saveMessage(false);
});

photoFile.addEventListener('change', () => {
  if (photoReader?.readyState === FileReader.LOADING) photoReader.abort();
  photo.hidden = true;
  photo.removeAttribute('src');
  photoStatus.textContent = '';
  const file = photoFile.files[0];
  if (!file) return;
  if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.type) || file.size > 10 * 1024 * 1024) {
    photoFile.value = '';
    photoStatus.textContent = tr('Use a JPEG, PNG, or WebP image up to 10 MB.', 'Use una imagen JPEG, PNG o WebP de hasta 10 MB.');
    return;
  }
  photoReader = new FileReader();
  photoReader.addEventListener('load', () => {
    photo.src = photoReader.result;
    photo.hidden = false;
  });
  photoReader.addEventListener('error', () => {
    photoStatus.textContent = tr('This image could not be opened.', 'No se pudo abrir esta imagen.');
  });
  photoReader.readAsDataURL(file);
});
photo.addEventListener('error', () => {
  photo.hidden = true;
  photoStatus.textContent = tr('This image could not be opened.', 'No se pudo abrir esta imagen.');
});

setLanguage(window.atlasLanguage?.base() ?? read('language') ?? 'en');
showDay();
