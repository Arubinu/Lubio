{{flutter_js}}
{{flutter_build_config}}
// No Flutter service worker (deprecated, it only unregisters itself): the
// app is kept for offline use by lubio_sw.js (see lubio_offline.js).
// Fonts for characters missing from Lubio's own (an emoji in a name...):
// served by this site (tool/web_fallback_fonts.py), never by Google.
// Skwasm (WebAssembly) runs on several threads only where the server sends
// the cross-origin isolation headers (Docker image); single thread elsewhere.
_flutter.loader.load({ config: { fontFallbackBaseUrl: 'fonts/', suppressMultithreadingWarning: true } });
