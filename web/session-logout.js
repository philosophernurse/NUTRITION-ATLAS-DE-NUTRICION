'use strict';
(() => {
  const button = document.getElementById('logoutBtn');
  if (!button) return;
  const status = document.createElement('p');
  status.id = 'sessionLogoutStatus';
  status.setAttribute('role', 'status');
  status.setAttribute('aria-live', 'polite');
  document.body.append(status);
  let busy = false, signedIn = false, completed = false, checkVersion = 0;
  let channel;
  try { channel = new BroadcastChannel('nourish-atlas-session'); } catch (_) {}
  const t = (en, es) => document.documentElement.lang === 'es' ? es : en;
  function paint() {
    const label = busy ? t('Logging off…', 'Cerrando sesión…') : t('Log off', 'Cerrar sesión');
    if (button.textContent !== label) button.textContent = label;
    button.hidden = !signedIn;
    button.classList.toggle('hidden', !signedIn);
    button.disabled = busy;
  }
  async function identity() {
    return fetch('/api/auth/me', {credentials: 'same-origin', cache: 'no-store', headers: {Accept: 'application/json'}});
  }
  async function check() {
    const version = ++checkVersion;
    try {
      const res = await identity();
      if (version !== checkVersion || completed || busy) return;
      if (res.ok) signedIn = true;
      else if (res.status === 401) signedIn = false;
      paint();
    } catch (_) { /* A temporary connection failure must not hide an existing session control. */ }
  }
  function finish(notify) {
    if (completed) return;
    completed = true;
    signedIn = false;
    ++checkVersion;
    if (notify && channel) channel.postMessage('signed-out');
    document.querySelectorAll('input, textarea').forEach(input => { input.value = ''; });
    document.querySelectorAll('main').forEach(main => main.replaceChildren());
    status.textContent = t('You are logged off.', 'Su sesión está cerrada.');
    paint();
    window.location.replace('/');
  }
  button.addEventListener('click', async event => {
    // Prevent the legacy handler from treating a failed revocation as success.
    event.preventDefault();
    event.stopImmediatePropagation();
    if (busy || completed) return;
    busy = true;
    ++checkVersion;
    status.textContent = '';
    paint();
    try {
      const current = await identity();
      if (current.status === 401) { finish(true); return; }
      if (!current.ok) throw new Error('Session check failed');
      const user = await current.json();
      if (!user.csrf) throw new Error('Missing session token');
      const res = await fetch('/api/auth/logout', {method: 'POST', credentials: 'same-origin', cache: 'no-store', headers: {Accept: 'application/json', 'X-CSRF-Token': user.csrf}});
      if (!res.ok && res.status !== 401) throw new Error('Log off failed');
      finish(true);
    } catch (_) {
      status.textContent = t('Could not log off. Check your connection and try again.', 'No se pudo cerrar la sesión. Compruebe su conexión e inténtelo de nuevo.');
    } finally { busy = false; paint(); }
  }, true);
  if (channel) channel.onmessage = event => { if (event.data === 'signed-out') finish(false); };
  new MutationObserver(paint).observe(button, {attributes: true, attributeFilter: ['class'], childList: true});
  new MutationObserver(paint).observe(document.documentElement, {attributes: true, attributeFilter: ['lang']});
  const workspace = document.getElementById('workspace');
  if (workspace) new MutationObserver(check).observe(workspace, {attributes: true, attributeFilter: ['class']});
  window.addEventListener('pageshow', check);
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') check(); });
  paint();
  check();
})();
