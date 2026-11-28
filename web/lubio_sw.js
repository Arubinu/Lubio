// SPDX-License-Identifier: GPL-3.0-or-later
//
// Lubio offline: every file of the app is served from this browser's cache
// once it has been loaded. A new version (VERSION, filled at build time by
// tool/web_offline.py) is downloaded in the background and takes over the
// next time the app is opened, so a page in use is never mixed with files
// of another version. Only the app's own files: nothing else goes through.
'use strict';

const VERSION = '__VERSION__';
const CACHE = 'lubio-' + VERSION;
// Small files needed to start; the rest (the app in WebAssembly or
// JavaScript, its engine) is kept as soon as it is used.
const SHELL = __SHELL__;

self.addEventListener('install', (event) => {
  // Straight from the site, not from the HTTP cache: all files of one version.
  event.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL.map((u) => new Request(u, { cache: 'reload' })))));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((names) =>
      Promise.all(names.filter((n) => n.startsWith('lubio-') && n !== CACHE).map((n) => caches.delete(n))),
    ),
  );
});

function ours(url) {
  const u = new URL(url);
  return u.origin === self.location.origin && u.pathname.startsWith(new URL(self.registration.scope).pathname);
}

// Same file whatever the query string (?v=...) and the fragment.
const keyOf = (url) => {
  const u = new URL(url);
  u.search = '';
  u.hash = '';
  return u.href;
};

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET' || !ours(req.url) || req.url.includes('/lubio_sw.js')) return;
  const isPage = req.mode === 'navigate';
  const key = isPage ? new URL('./', self.registration.scope).href : keyOf(req.url);
  event.respondWith(
    (async () => {
      let c;
      try {
        c = await caches.open(CACHE);
        const hit = await c.match(key);
        if (hit) return hit;
      } catch (e) {
        // Browser storage unavailable: straight to the network.
      }
      const res = await (isPage ? fetch(req) : fetch(req.url, { cache: 'no-cache', credentials: 'same-origin' }));
      if (c && res.ok && res.type === 'basic') c.put(key, res.clone()).catch(() => {});
      return res;
    })(),
  );
});

// From lubio_offline.js: files the page loaded before the worker was there.
self.addEventListener('message', (event) => {
  const urls = event.data && Array.isArray(event.data.keep) ? event.data.keep : [];
  event.waitUntil(
    caches.open(CACHE).then((c) =>
      Promise.all(
        urls
          .filter((u) => typeof u === 'string' && ours(u) && !u.endsWith('.symbols'))
          .map(async (u) => {
            const key = keyOf(u);
            if (await c.match(key)) return;
            const res = await fetch(key, { cache: 'no-cache' });
            if (res.ok && res.type === 'basic') await c.put(key, res);
          }),
      ).catch(() => {}),
    ),
  );
});
