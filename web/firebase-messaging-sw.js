importScripts('https://www.gstatic.com/firebasejs/9.0.0/firebase-app-compat.js');
importScripts('https://www.gstatic.com/firebasejs/9.0.0/firebase-messaging-compat.js');

firebase.initializeApp({
  apiKey: 'AIzaSyA1gcC-wHsfE6KBo3z4sg2qKBlaQL4wiM4',
  appId: '1:574596760663:web:a50b4bb13552fe52a6cf12',
  messagingSenderId: '574596760663',
  projectId: 'itsadate-34f9e',
  authDomain: 'itsadate-34f9e.firebaseapp.com',
  storageBucket: 'itsadate-34f9e.firebasestorage.app',
});

const messaging = firebase.messaging();

messaging.onBackgroundMessage((payload) => {
  console.log('[firebase-messaging-sw.js] Received background message ', payload);
  const notificationTitle = payload.notification.title;
  const notificationOptions = {
    body: payload.notification.body,
    icon: '/icons/Icon-192.png'
  };

  self.registration.showNotification(notificationTitle, notificationOptions);
});
