self.addEventListener('push', (event) => {
  event.waitUntil((async () => {
    const windows = await clients.matchAll({ type: 'window', includeUncontrolled: true });
    if (windows.some((window) => window.visibilityState === 'visible')) return;
    let title = 'เตียงดูแล';
    let body = '';
    try {
      const data = event.data ? event.data.json() : {};
      if (typeof data.title === 'string' && data.title) title = data.title;
      if (typeof data.body === 'string') body = data.body;
    } catch (_) {}
    await self.registration.showNotification(title, {
      body,
      icon: 'icons/Icon-192.png',
    });
  })());
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(clients.openWindow('/'));
});
