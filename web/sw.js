// Offline play. The build fills in the file list and a fingerprint of their contents, so a
// release is fetched as one set and never mixed with the one before it.
const CACHE = 'deliver-or-die-__STAMP__', FILES = __FILES__;
self.addEventListener('install', e => e.waitUntil(caches.open(CACHE).then(c => c.addAll(FILES.map(f => new Request(f, { cache: 'reload' }))))));
self.addEventListener('activate', e => e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('deliver-or-die-') && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim())));
self.addEventListener('fetch', e => { const u = new URL(e.request.url); if (e.request.method !== 'GET' || u.origin !== location.origin || e.request.headers.has('range')) return; u.search = ''; e.respondWith(caches.open(CACHE).then(c => c.match(u.href)).then(hit => hit ?? fetch(e.request))); });
