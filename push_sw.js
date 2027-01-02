// HINKredience° – oznámení od rodiny (web push) a spuštění bez internetu.
//
// Soubory aplikace (stejný původ, GET) se načítají nejdřív ze sítě, takže
// je vždy vidět nejnovější verze. Kopie v mezipaměti se použije jen tehdy,
// když síť nedopoví. Recepty, přihlášení a další data jsou v IndexedDB
// a localStorage – ty service worker nikdy nemaže ani nemění.
// Požadavky na server (Supabase, jiný původ) ani kontrola aktualizací
// (cache: 'no-store') se do mezipaměti nikdy neukládají.

const CACHE = 'hink-app-v1';
const SHELL = [
  './',
  'index.html',
  'flutter_bootstrap.js',
  'flutter.js',
  'main.dart.js',
  'manifest.json',
  'push.js',
  'ocr.js',
  'favicon.png',
  'icons/Icon-192.png',
  'assets/assets/images/portrait-still.webp',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      // Každý soubor zvlášť: chybějící soubor nesmí zastavit instalaci.
      await Promise.all(
        SHELL.map((url) =>
          fetch(url, { cache: 'no-cache' })
            .then((res) => (res.ok ? cache.put(url, res) : null))
            .catch(() => null),
        ),
      );
      await self.skipWaiting();
    })(),
  );
});

self.addEventListener('activate', (event) =>
  event.waitUntil(
    (async () => {
      for (const key of await caches.keys()) {
        if (key.startsWith('hink-app-') && key !== CACHE) await caches.delete(key);
      }
      await self.clients.claim();
    })(),
  ),
);

function timeout(ms) {
  return new Promise((_, reject) => setTimeout(() => reject(new Error('timeout')), ms));
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET' || req.cache === 'no-store') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  if (!url.href.startsWith(self.registration.scope)) return;
  if (url.pathname.endsWith('/push_sw.js') || url.pathname.endsWith('/apk.json')) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE);
      const navigate = req.mode === 'navigate';
      const cached = await cache.match(req, { ignoreSearch: navigate });
      const network = fetch(req).then((res) => {
        if (res.ok && res.type === 'basic') cache.put(req, res.clone()).catch(() => {});
        return res;
      });
      try {
        // Při pomalém signálu nečekat donekonečna, když máme kopii.
        return cached ? await Promise.race([network, timeout(6000)]) : await network;
      } catch (_) {
        if (cached) return cached;
        if (navigate) {
          const shell = (await cache.match('index.html')) || (await cache.match('./'));
          if (shell) return shell;
        }
        return Response.error();
      }
    })(),
  );
});

self.addEventListener('push', (event) => {
  let data = {};
  try {
    data = event.data ? event.data.json() : {};
  } catch (_) {
    data = { body: event.data ? event.data.text() : '' };
  }
  const title = data.title || 'HINKredience°';
  event.waitUntil(
    self.registration.showNotification(title, {
      body: data.body || '',
      tag: data.tag || undefined,
      renotify: Boolean(data.tag),
      icon: 'icons/Icon-192.png',
      badge: 'icons/Icon-192.png',
      data: { url: self.registration.scope },
    }),
  );
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const url = (event.notification.data && event.notification.data.url) || self.registration.scope;
  event.waitUntil(
    (async () => {
      const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
      for (const client of windows) {
        if (client.url.startsWith(self.registration.scope) && 'focus' in client) {
          return client.focus();
        }
      }
      return self.clients.openWindow(url);
    })(),
  );
});
