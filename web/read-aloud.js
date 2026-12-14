'use strict';

(() => {
  const synthesis = window.speechSynthesis;
  let run = 0;
  let utterance;
  const language = () => document.documentElement.lang === 'es' ? 'es' : 'en';
  const stop = () => {
    run++;
    synthesis?.cancel();
    utterance = null;
  };
  const status = document.querySelector('[data-read-status]');
  const sayStatus = (en, es) => {
    if (status) status.textContent = language() === 'es' ? es : en;
  };

  for (const button of document.querySelectorAll('[data-read-target]')) {
    button.addEventListener('click', () => {
      stop();
      if (!synthesis || !window.SpeechSynthesisUtterance) {
        sayStatus('Read aloud is unavailable in this browser.', 'La lectura en voz alta no está disponible en este navegador.');
        return;
      }
      const mode = button.dataset.readTarget;
      const section = mode === 'current'
        ? document.getElementById(location.hash.slice(1)) || document.querySelector('main header')
        : mode === 'workspace'
          ? document.querySelector('#workspace:not(.hidden) .view:not(.hidden)') || document.querySelector('#loginPanel')
          : document.querySelector(mode);
      const text = section?.innerText.trim();
      if (!text) return;
      const lang = language();
      const locale = lang === 'es' ? 'es-US' : 'en-US';
      const voices = synthesis.getVoices().filter(voice => voice.localService && voice.lang.toLowerCase().startsWith(lang));
      const voice = voices.find(candidate => candidate.lang.toLowerCase() === locale.toLowerCase()) ?? voices[0];
      if (mode === 'workspace' && section.closest('#workspace') && !voice) {
        sayStatus('Enable a device voice for this language to read the signed-in workspace.', 'Active una voz del dispositivo en este idioma para leer el espacio de su cuenta.');
        return;
      }
      const words = text.split(/\s+/);
      const chunks = [];
      let chunk = '';
      for (const word of words) {
        if (chunk && chunk.length + word.length > 240) {
          chunks.push(chunk);
          chunk = '';
        }
        chunk += (chunk ? ' ' : '') + word;
      }
      if (chunk) chunks.push(chunk);
      const id = run;
      function next(index) {
        if (run !== id || index >= chunks.length) return;
        utterance = new SpeechSynthesisUtterance(chunks[index]);
        utterance.lang = locale;
        utterance.rate = 0.9;
        if (voice) utterance.voice = voice;
        utterance.onend = () => next(index + 1);
        utterance.onerror = event => {
          if (run === id && !['canceled', 'interrupted'].includes(event.error)) {
            sayStatus('This device could not read the text. Check the device voice settings.', 'El dispositivo no pudo leer el texto. Revise la configuración de voz.');
          }
        };
        synthesis.speak(utterance);
      }
      sayStatus('', '');
      next(0);
    });
  }
  for (const button of document.querySelectorAll('[data-read-stop]')) button.addEventListener('click', stop);
  function updateGuestLinks() {
    for (const link of document.querySelectorAll('[data-guest-entry]')) {
      const url = new URL(link.href, location.origin);
      url.searchParams.set('lang', window.atlasLanguage?.current() ?? language());
      link.href = url.pathname + url.search + url.hash;
    }
  }
  updateGuestLinks();
  new MutationObserver(() => {
    stop();
    sayStatus('', '');
    updateGuestLinks();
  }).observe(document.documentElement, {attributes: true, attributeFilter: ['lang']});
  window.addEventListener('pagehide', stop);
  window.addEventListener('hashchange', stop);
})();
