'use strict';

const cacheName = 'nourish-atlas-guest-v3';
const assets = [
  '/static/try.html', '/static/try.css', '/static/try.js', '/static/local-profile.js', '/static/read-aloud.js',
  '/static/community.html', '/static/community.css', '/static/community.js',
  '/static/atlas-addon-language.js', '/static/atlas-language.css', '/static/language-guides.html', '/static/language-guides.css',
  '/static/photo-diary.html', '/static/photo-diary.js', '/static/photo-depth.js', '/static/atlas-addons.css',
  '/static/nourish.webmanifest', '/static/nourish-192.png', '/static/nourish-512.png',
];
const paths = new Set(assets);
self.addEventListener('install', event => {
  event.waitUntil(caches.open(cacheName).then(cache =>
    cache.addAll(assets.map(path => new Request(path, {credentials: 'omit', cache: 'reload'})))
  ));
});
self.addEventListener('activate', event => {
  event.waitUntil(caches.keys().then(keys => Promise.all(keys
    .filter(key => key.startsWith('nourish-atlas-guest-') && key !== cacheName)
    .map(key => caches.delete(key)))));
});
self.addEventListener('fetch', event => {
  const request = event.request;
  const url = new URL(request.url);
  if (request.method !== 'GET' || url.origin !== self.location.origin || !paths.has(url.pathname)) return;
  event.respondWith(fetch(request).catch(async () => {
    const cache = await caches.open(cacheName);
    return await cache.match(url.pathname) ?? Response.error();
  }));
});
