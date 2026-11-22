'use strict';

window.atlasLocalJournal = (() => {
  const storageKey = 'nourish-atlas.guest-journal.v1';
  const aad = new TextEncoder().encode('Nourish Atlas local journal v1');
  const idleMs = 15 * 60 * 1000;
  let unlocked = null;
  let timer;
  let generation = 0;

  function lock() {
    generation++;
    unlocked = null;
    clearTimeout(timer);
  }

  function refreshIdle() {
    if (!unlocked) return;
    if (Date.now() >= unlocked.expires) {
      lock();
      window.dispatchEvent(new Event('atlas-profile-lock'));
      return;
    }
    unlocked.expires = Date.now() + idleMs;
    clearTimeout(timer);
    timer = setTimeout(() => {
      lock();
      window.dispatchEvent(new Event('atlas-profile-lock'));
    }, idleMs);
  }

  function checkedDays(value) {
    if (!value || typeof value !== 'object' || Array.isArray(value) ||
        Object.entries(value).some(([date, note]) => !/^\d{4,}-\d{2}-\d{2}$/.test(date) || typeof note !== 'string')) {
      throw Error('Invalid journal');
    }
    return value;
  }

  function snapshot() {
    const raw = localStorage.getItem(storageKey);
    const record = raw === null ? {} : JSON.parse(raw);
    if (unlocked && (raw !== unlocked.raw || Date.now() >= unlocked.expires)) lock();
    if (record?.format === 'atlas-encrypted-journal-v1') {
      return unlocked ? {mode: 'open', days: unlocked.days, raw, record}
        : {mode: 'locked', days: null, raw, record};
    }
    return {mode: 'guest', days: checkedDays(record), raw};
  }

  function state() {
    try {
      const {mode, days} = snapshot();
      return {mode, days: days ? {...days} : null};
    } catch {
      return {mode: 'unavailable', days: null};
    }
  }

  async function commit(expected, value, allowed = () => true) {
    function write() {
      if (!allowed() || localStorage.getItem(storageKey) !== expected) throw Error('Journal changed');
      localStorage.setItem(storageKey, value);
    }
    if (navigator.locks) await navigator.locks.request(storageKey, write);
    else write();
  }

  function encode(bytes) {
    let binary = '';
    for (let i = 0; i < bytes.length; i += 8192) binary += String.fromCharCode(...bytes.subarray(i, i + 8192));
    return btoa(binary);
  }

  function decode(value) {
    return Uint8Array.from(atob(value), char => char.charCodeAt(0));
  }

  async function derive(passphrase, salt) {
    const material = await crypto.subtle.importKey(
      'raw', new TextEncoder().encode(passphrase), 'PBKDF2', false, ['deriveKey']
    );
    return crypto.subtle.deriveKey(
      {name: 'PBKDF2', hash: 'SHA-256', salt, iterations: 600000}, material,
      {name: 'AES-GCM', length: 256}, false, ['encrypt', 'decrypt']
    );
  }

  async function encrypted(days, key, salt) {
    const iv = crypto.getRandomValues(new Uint8Array(12));
    const data = new TextEncoder().encode(JSON.stringify(days));
    const ciphertext = await crypto.subtle.encrypt({name: 'AES-GCM', iv, additionalData: aad}, key, data);
    return JSON.stringify({
      format: 'atlas-encrypted-journal-v1', salt: encode(salt), iv: encode(iv),
      ciphertext: encode(new Uint8Array(ciphertext)),
    });
  }

  function openSession(key, salt, raw, days) {
    unlocked = {key, salt, raw, days, expires: Date.now() + idleMs};
    refreshIdle();
  }

  async function create(passphrase) {
    const previous = snapshot();
    if (previous.mode !== 'guest' || passphrase.trim().length < 12) throw Error('Invalid setup');
    const attempt = generation;
    const salt = crypto.getRandomValues(new Uint8Array(16));
    const key = await derive(passphrase, salt);
    const raw = await encrypted(previous.days, key, salt);
    if (attempt !== generation) throw Error('Setup canceled');
    await commit(previous.raw, raw, () => attempt === generation);
    if (attempt === generation) openSession(key, salt, raw, previous.days);
  }

  async function unlock(passphrase) {
    const previous = snapshot();
    if (previous.mode !== 'locked') throw Error('Invalid unlock');
    const attempt = generation;
    const salt = decode(previous.record.salt);
    const iv = decode(previous.record.iv);
    if (salt.length !== 16 || iv.length !== 12) throw Error('Invalid journal');
    const key = await derive(passphrase, salt);
    const plaintext = await crypto.subtle.decrypt(
      {name: 'AES-GCM', iv, additionalData: aad}, key, decode(previous.record.ciphertext)
    );
    const days = checkedDays(JSON.parse(new TextDecoder().decode(plaintext)));
    if (attempt !== generation || localStorage.getItem(storageKey) !== previous.raw) throw Error('Journal changed');
    openSession(key, salt, previous.raw, days);
  }

  async function save(days) {
    const previous = snapshot();
    if (previous.mode === 'locked') throw Error('Journal locked');
    checkedDays(days);
    if (previous.mode === 'guest') {
      await commit(previous.raw, JSON.stringify(days));
      return;
    }
    const session = unlocked;
    const raw = await encrypted(days, session.key, session.salt);
    if (unlocked !== session || Date.now() >= session.expires) throw Error('Journal locked');
    await commit(previous.raw, raw, () => unlocked === session && Date.now() < session.expires);
    if (unlocked === session) openSession(session.key, session.salt, raw, days);
  }

  for (const event of ['pointerdown', 'keydown']) window.addEventListener(event, refreshIdle);
  window.addEventListener('storage', event => {
    if (event.key === storageKey || event.key === null) {
      lock();
      window.dispatchEvent(new Event('atlas-profile-lock'));
    }
  });
  window.addEventListener('pagehide', lock);
  window.addEventListener('pageshow', event => {
    if (event.persisted) window.dispatchEvent(new Event('atlas-profile-lock'));
  });
  return {state, create, unlock, lock, save};
})();
