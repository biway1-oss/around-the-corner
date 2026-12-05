/* Around the Corner: push-only worker. Never cache account or payment data. */
self.addEventListener('install',event=>{event.waitUntil(self.skipWaiting());});
self.addEventListener('activate',event=>{event.waitUntil(self.clients.claim());});
self.addEventListener('push',event=>{
 // Deliberately ignore payload content: no private details on lock screens.
 event.waitUntil(self.registration.showNotification('Around the Corner',{
  body:'You have a new update. Open the app to check your notifications.',
  icon:new URL('app-icon.svg',self.registration.scope).href,
  tag:'atc-marketplace-update'
 }));
});
self.addEventListener('notificationclick',event=>{
 event.notification.close();
 const home=new URL('./',self.registration.scope);
 event.waitUntil((async()=>{
  const windows=await self.clients.matchAll({type:'window',includeUncontrolled:true});
  const existing=windows.find(c=>{const url=new URL(c.url);return url.origin===home.origin&&url.pathname.startsWith(home.pathname);});
  if(existing){await existing.focus();existing.postMessage({type:'ATC_OPEN_NOTIFICATIONS'});return;}
  home.hash='notifications';
  await self.clients.openWindow(home.href);
 })());
});
