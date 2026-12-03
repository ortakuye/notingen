// Network-only: never persist notes, credentials, login pages or API responses.
self.addEventListener("install", () => self.skipWaiting());
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()));
self.addEventListener("fetch", event => {
  if (event.request.mode !== "navigate" || event.request.method !== "GET") return;
  event.respondWith(fetch(event.request).catch(() => new Response(
    '<!doctype html><html lang="tr"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="theme-color" content="#202428"><title>NOTINGEN · Bağlantı yok</title><body style="background:#202428;color:#fff;font:18px system-ui;padding:32px;max-width:600px;margin:auto"><h1>NOTINGEN</h1><h2>İnternet bağlantısı yok</h2><p>Notlarınızı açmak ve kaydetmek için bağlantınızı kontrol edin.</p><p>Bu uygulama çevrimdışı not saklamaz.</p><a style="color:#b3a8ff" href="/admin/notingen">Yeniden dene</a></body></html>',
    {status:503, headers:{"Content-Type":"text/html; charset=utf-8","Cache-Control":"no-store"}}
  )));
});
