// SPDX-License-Identifier: GPL-3.0-or-later
//
// Lubio on the web, offline: registers lubio_sw.js, which keeps the files of
// the app in this browser. The engine variant (CanvasKit or Skwasm) depends
// on the browser and is loaded before the worker takes over: once the app is
// shown, the list of files actually used is sent to the worker to keep.
//
// Also asks the browser not to erase Lubio's data when space runs low.
(() => {
  'use strict';
  if (!('serviceWorker' in navigator) || !window.isSecureContext) return;

  function used() {
    const here = location.origin;
    const urls = performance.getEntriesByType('resource').map((e) => e.name);
    urls.push(location.href.split('#')[0]);
    return urls.filter((u) => u.startsWith(here) && !u.includes('/lubio_sw.js'));
  }

  async function keep() {
    const reg = await navigator.serviceWorker.ready;
    if (reg.active) reg.active.postMessage({ keep: used() });
  }

  window.addEventListener('load', () => {
    navigator.serviceWorker.register('lubio_sw.js').catch((e) => console.warn('offline mode unavailable', e));
    if (navigator.storage && navigator.storage.persist) navigator.storage.persist().catch(() => {});
  });
  window.addEventListener('flutter-first-frame', () => setTimeout(() => keep().catch(() => {}), 2000));
})();
