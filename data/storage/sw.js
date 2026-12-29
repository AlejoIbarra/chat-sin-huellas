/* Service worker de Chat Sin Huellas. Reemplaza el de Chatwoot 4.18.0, que hace lo mismo sin el número en el ícono.
   Recibe los avisos con el chat cerrado (los envía Chatwoot), pone cuántos hay en el ícono de la aplicación instalada y, al tocar uno, abre
   ese chat. En iPhone el ícono lleva el número; en Android el punto lo pone el sistema mientras el aviso esté sin leer.
   Los avisos con el chat abierto los arma vueapp.html.erb (sh:avisos). */
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

const ventanas = () => self.clients.matchAll({ type: 'window', includeUncontrolled: true });

async function contar() {
  if (!self.navigator.setAppBadge) return;
  const avisos = await self.registration.getNotifications();
  await self.navigator.setAppBadge(Math.max(avisos.length, 1));
}

self.addEventListener('push', (e) => {
  const aviso = (e.data && e.data.json()) || {};
  e.waitUntil((async () => {
    // Con el chat a la vista ya suena y se ve el mensaje. Safari exige mostrar siempre algo: si no, quita el permiso
    const safari = !/Chrome|Chromium|Firefox/.test(self.navigator.userAgent);
    if (!safari && (await ventanas()).some((v) => v.focused)) return;
    // Chatwoot manda tipo_CHAT_AVISO; un solo aviso por chat, el mismo que usa la página
    const chat = /_(\d+)_\d+$/.exec(aviso.tag || '')?.[1];
    const tag = chat ? `sh-chat-${chat}` : aviso.tag;
    const [previo] = await self.registration.getNotifications({ tag });
    // Si la página ya avisó de este chat, con el nombre y el mensaje, se deja lo suyo
    if (previo?.data?.pagina && Date.now() - previo.data.pagina < 15000) return;
    await self.registration.showNotification('Chat Sin Huellas', { body: aviso.title, tag, renotify: Boolean(tag), icon: '/brand-assets/logo.png', data: { url: aviso.url } });
    await contar().catch(() => {});
  })());
});

self.addEventListener('notificationclick', (e) => {
  const url = e.notification.data?.url;
  e.notification.close();
  if (!url) return;
  e.waitUntil((async () => {
    const abierta = (await ventanas()).find((v) => new URL(v.url).pathname.startsWith('/app/accounts/'));
    if (!abierta) { await self.clients.openWindow(url); return; }
    await abierta.focus();
    abierta.postMessage({ shAbrir: url });
  })());
});
