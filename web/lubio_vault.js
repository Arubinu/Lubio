// SPDX-License-Identifier: GPL-3.0-or-later
//
// Lubio on the web: the key that encrypts the health data in this browser
// (lib/core/storage/web_vault_js.dart calls it).
//
// The data key is an AES-256-GCM key the browser keeps "non-extractable":
// pages can use it, nobody can read or copy it. What opens it is chosen in
// the app (Settings > Privacy):
//   device      kept in IndexedDB, opened automatically;
//   passkey     wrapped with a secret from the passkey (WebAuthn PRF
//               extension): fingerprint, face or device code at each opening;
//   passphrase  wrapped with a key derived from a phrase (PBKDF2-SHA256).
// Values: "enc1:" + base64(nonce | ciphertext | tag), as on Android.
(() => {
  'use strict';
  const DB = 'lubio-vault';
  const STORE = 'keys';
  const META = 'lubio.vault';
  const subtle = crypto.subtle;
  const enc = new TextEncoder();
  const dec = new TextDecoder();
  const PASSPHRASE_ITERATIONS = 600000;

  /** Data key in memory, null while locked. */
  let key = null;

  const rnd = (n) => crypto.getRandomValues(new Uint8Array(n));

  function b64(buf) {
    const bytes = new Uint8Array(buf);
    let s = '';
    for (let i = 0; i < bytes.length; i += 0x8000) {
      s += String.fromCharCode.apply(null, bytes.subarray(i, i + 0x8000));
    }
    return btoa(s);
  }

  function unb64(s) {
    const bin = atob(s);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }

  function db() {
    return new Promise((resolve, reject) => {
      const r = indexedDB.open(DB, 1);
      r.onupgradeneeded = () => r.result.createObjectStore(STORE);
      r.onsuccess = () => resolve(r.result);
      r.onerror = () => reject(r.error);
    });
  }

  async function idb(mode, action) {
    const d = await db();
    return new Promise((resolve, reject) => {
      const tx = d.transaction(STORE, mode);
      const r = action(tx.objectStore(STORE));
      tx.oncomplete = () => { d.close(); resolve(r && r.result); };
      tx.onerror = () => { d.close(); reject(tx.error); };
    });
  }

  const meta = () => JSON.parse(localStorage.getItem(META) || 'null');
  const setMeta = (m) => (m ? localStorage.setItem(META, JSON.stringify(m)) : localStorage.removeItem(META));

  /** A fresh data key: raw bytes (to wrap, then erased) and the usable key. */
  async function newDataKey() {
    const raw = rnd(32);
    const k = await subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
    return [raw, k];
  }

  async function wrap(raw, kek) {
    const iv = rnd(12);
    const wrapped = await subtle.encrypt({ name: 'AES-GCM', iv }, kek, raw);
    raw.fill(0);
    return { iv: b64(iv), wrapped: b64(wrapped) };
  }

  async function unwrap(m, kek) {
    const raw = new Uint8Array(await subtle.decrypt({ name: 'AES-GCM', iv: unb64(m.iv) }, kek, unb64(m.wrapped)));
    const k = await subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
    raw.fill(0);
    return k;
  }

  async function passphraseKek(phrase, salt, iterations) {
    const base = await subtle.importKey('raw', enc.encode(phrase), 'PBKDF2', false, ['deriveKey']);
    return subtle.deriveKey(
      { name: 'PBKDF2', hash: 'SHA-256', salt, iterations },
      base,
      { name: 'AES-GCM', length: 256 },
      false,
      ['encrypt', 'decrypt'],
    );
  }

  async function secretKek(secret, salt) {
    const base = await subtle.importKey('raw', secret, 'HKDF', false, ['deriveKey']);
    return subtle.deriveKey(
      { name: 'HKDF', hash: 'SHA-256', salt, info: enc.encode('lubio-web-data-key') },
      base,
      { name: 'AES-GCM', length: 256 },
      false,
      ['encrypt', 'decrypt'],
    );
  }

  /** Secret of the passkey for [salt]: needs the user's gesture. */
  async function prf(credId, salt) {
    const cred = await navigator.credentials.get({
      publicKey: {
        challenge: rnd(32),
        allowCredentials: [{ type: 'public-key', id: credId }],
        userVerification: 'required',
        timeout: 120000,
        extensions: { prf: { eval: { first: salt } } },
      },
    });
    const r = cred.getClientExtensionResults().prf;
    if (!r || !r.results || !r.results.first) throw new Error('prf-unsupported');
    return r.results.first;
  }

  window.lubioVault = {
    /** 'none' (never set up), 'device', 'passkey' or 'passphrase'. */
    mode: () => (meta() || {}).mode || 'none',

    ready: () => key !== null,

    async passkeySupported() {
      if (!window.PublicKeyCredential || !window.isSecureContext) return false;
      try {
        if (PublicKeyCredential.getClientCapabilities) {
          const c = await PublicKeyCredential.getClientCapabilities();
          if (c['extension:prf'] !== undefined) return c['extension:prf'] === true;
        }
      } catch (e) { /* older browser: try the authenticator */ }
      try {
        return await PublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable();
      } catch (e) {
        return false;
      }
    },

    async setupDevice() {
      const [raw, k] = await newDataKey();
      raw.fill(0);
      await idb('readwrite', (s) => s.put(k, 'device'));
      key = k;
      setMeta({ mode: 'device' });
    },

    async unlockDevice() {
      const k = await idb('readonly', (s) => s.get('device'));
      if (!k) return false;
      key = k;
      return true;
    },

    async setupPassphrase(phrase) {
      const salt = rnd(16);
      const kek = await passphraseKek(phrase, salt, PASSPHRASE_ITERATIONS);
      const [raw, k] = await newDataKey();
      const w = await wrap(raw, kek);
      await idb('readwrite', (s) => s.clear());
      key = k;
      setMeta({ mode: 'passphrase', salt: b64(salt), iterations: PASSPHRASE_ITERATIONS, ...w });
    },

    async unlockPassphrase(phrase) {
      const m = meta();
      try {
        key = await unwrap(m, await passphraseKek(phrase, unb64(m.salt), m.iterations));
        return true;
      } catch (e) {
        return false;
      }
    },

    /** Creates a passkey for Lubio on this site; throws when cancelled or
     *  when the authenticator cannot give a secret (PRF). */
    async setupPasskey(name) {
      const salt = rnd(32);
      const cred = await navigator.credentials.create({
        publicKey: {
          rp: { name },
          user: { id: rnd(16), name, displayName: name },
          challenge: rnd(32),
          pubKeyCredParams: [{ type: 'public-key', alg: -7 }, { type: 'public-key', alg: -257 }],
          authenticatorSelection: { residentKey: 'preferred', userVerification: 'required' },
          timeout: 120000,
          extensions: { prf: { eval: { first: salt } } },
        },
      });
      const ext = cred.getClientExtensionResults().prf;
      if (!ext || ext.enabled === false) throw new Error('prf-unsupported');
      // Some authenticators only give the secret on use: ask once more.
      const secret = (ext.results && ext.results.first) || (await prf(cred.rawId, salt));
      const hkdfSalt = rnd(16);
      const [raw, k] = await newDataKey();
      const w = await wrap(raw, await secretKek(secret, hkdfSalt));
      await idb('readwrite', (s) => s.clear());
      key = k;
      setMeta({ mode: 'passkey', credId: b64(cred.rawId), salt: b64(salt), hkdfSalt: b64(hkdfSalt), ...w });
    },

    async unlockPasskey() {
      const m = meta();
      try {
        const secret = await prf(unb64(m.credId), unb64(m.salt));
        key = await unwrap(m, await secretKek(secret, unb64(m.hkdfSalt)));
        return true;
      } catch (e) {
        return false;
      }
    },

    async seal(text) {
      if (!key) throw new Error('locked');
      const iv = rnd(12);
      const ct = new Uint8Array(await subtle.encrypt({ name: 'AES-GCM', iv }, key, enc.encode(text)));
      const out = new Uint8Array(12 + ct.length);
      out.set(iv);
      out.set(ct, 12);
      return 'enc1:' + b64(out);
    },

    async open(sealed) {
      if (!key) throw new Error('locked');
      const b = unb64(sealed.slice(5));
      const clear = await subtle.decrypt({ name: 'AES-GCM', iv: b.subarray(0, 12) }, key, b.subarray(12));
      return dec.decode(clear);
    },

    /** Forgets the key (the data becomes unreadable). */
    async reset() {
      key = null;
      setMeta(null);
      await idb('readwrite', (s) => s.clear());
    },
  };
})();
