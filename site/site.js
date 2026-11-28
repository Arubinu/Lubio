// SPDX-License-Identifier: GPL-3.0-or-later
// Presentation page: French or English, links to the repository.
(() => {
  'use strict';
  const button = document.getElementById('lang');
  const nodes = document.querySelectorAll('[data-en], [data-en-src], [data-en-alt], [data-en-label]');
  // French is in the page; keep it to switch back.
  nodes.forEach((n) => {
    if (n.dataset.en) n.dataset.fr = n.textContent;
    if (n.dataset.enSrc) n.dataset.frSrc = n.getAttribute('src');
    if (n.dataset.enAlt) n.dataset.frAlt = n.getAttribute('alt');
    if (n.dataset.enLabel) n.dataset.frLabel = n.getAttribute('aria-label');
  });

  function show(lang) {
    const en = lang === 'en';
    nodes.forEach((n) => {
      if (n.dataset.en) n.textContent = en ? n.dataset.en : n.dataset.fr;
      if (n.dataset.enSrc) n.setAttribute('src', en ? n.dataset.enSrc : n.dataset.frSrc);
      if (n.dataset.enAlt) n.setAttribute('alt', en ? n.dataset.enAlt : n.dataset.frAlt);
      if (n.dataset.enLabel) n.setAttribute('aria-label', en ? n.dataset.enLabel : n.dataset.frLabel);
    });
    document.documentElement.lang = lang;
    document.title = en ? 'Lubio · pill and treatment reminders' : 'Lubio · rappels de pilule et de traitements';
    button.textContent = en ? 'FR' : 'EN';
    button.setAttribute('aria-label', en ? 'Français' : 'English');
  }

  let lang = (navigator.language || 'fr').toLowerCase().startsWith('fr') ? 'fr' : 'en';
  if (lang === 'en') show('en');
  button.addEventListener('click', () => {
    lang = lang === 'fr' ? 'en' : 'fr';
    show(lang);
  });

  // https://<user>.github.io/<repo>/ -> https://github.com/<user>/<repo>
  const host = location.hostname.split('.');
  let repo = 'https://github.com/';
  if (host.length > 2 && host[1] === 'github') {
    repo += host[0] + '/' + location.pathname.split('/')[1];
  }
  document.getElementById('source').href = repo;
  for (const id of ['android', 'android2']) {
    document.getElementById(id).href = repo + (repo.endsWith('/') ? '' : '/releases/latest');
  }
})();
