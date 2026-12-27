// ============================================================================
// سرویس‌ورکر وب شاهنامه — کشِ نسخه‌محور برای بازدیدهای بعدی فوری
// ----------------------------------------------------------------------------
// استراتژی:
//  • updates.json و صفحهٔ اصلی: شبکه‌محور (همیشه تازه‌ترین نسخه؛ آفلاین از کش)
//  • بقیهٔ فایل‌های همین دامنه (assetها، js، wasm، فونت‌ها): کش‌محور
//  • نام کش از نسخهٔ موجود در updates.json می‌آید؛ با هر ریلیز، کشِ کهنه
//    پاک و همه‌چیز یک‌بار تازه گرفته می‌شود — نه فایل کهنه، نه دانلود بی‌دلیل.
//  • درخواست‌های دامنهٔ دیگر (کانواس‌کیت/کاشی نقشه) دست‌نخورده رد می‌شوند.
// ============================================================================
const FALLBACK_CACHE = 'shahnameh-cache';
let versionCache = null;
let versionFetch = null;

function cacheNameFor(v) {
  return v ? `shahnameh-cache-${v}` : FALLBACK_CACHE;
}

async function getAppVersion() {
  if (versionCache) return versionCache;
  if (!versionFetch) {
    versionFetch = fetch('updates.json', { cache: 'no-store' })
      .then((r) => (r.ok ? r.json() : null))
      .then((d) => {
        const v =
          d && d.latestVersion && d.latestVersion.name
            ? String(d.latestVersion.name)
            : null;
        versionCache = v;
        return versionCache;
      })
      .catch(() => null);
  }
  return versionFetch;
}

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const current = cacheNameFor(await getAppVersion());
      const names = await caches.keys();
      await Promise.all(
        names
          .filter((n) => n.startsWith('shahnameh-cache') && n !== current)
          .map((n) => caches.delete(n))
      );
      await self.clients.claim();
    })()
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  let url;
  try {
    url = new URL(req.url);
  } catch (_) {
    return;
  }
  if (url.origin !== self.location.origin) return;

  const path = url.pathname;
  const isNavigation = req.mode === 'navigate';
  const isUpdates = path.endsWith('/updates.json');

  if (isNavigation || isUpdates) {
    event.respondWith(
      (async () => {
        try {
          const fresh = await fetch(req);
          if (isUpdates && fresh.ok) {
            const cache = await caches.open(cacheNameFor(await getAppVersion()));
            cache.put(req, fresh.clone());
          }
          return fresh;
        } catch (_) {
          const cached = await caches.match(req);
          return cached || Response.error();
        }
      })()
    );
    return;
  }

  event.respondWith(
    (async () => {
      const cache = await caches.open(cacheNameFor(await getAppVersion()));
      const hit = await cache.match(req);
      if (hit) return hit;
      try {
        const fresh = await fetch(req);
        if (fresh.ok && fresh.type === 'basic') cache.put(req, fresh.clone());
        return fresh;
      } catch (_) {
        const fallback = await caches.match(req);
        return fallback || Response.error();
      }
    })()
  );
});
