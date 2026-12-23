# Lanzamiento: lo que falta encender

El código ya está listo para cada paso. Lo que queda depende de pagos, cuentas o
datos del municipio. Van en el orden en que conviene hacerlos.

## 1. Firebase: subir reglas y funciones

Ya probado en el emulador (`npm run probar:reglas` en `backend/`, 99 pruebas).

```bash
cd backend
npm run reglas:desplegar                 # Firestore + Storage
cd functions && npm install && cd ..
firebase deploy --only functions         # incluye vecinoEligeMunicipio
```

Qué cambia:
- Los vecinos pueden registrar su teléfono para recibir notificaciones
  (`usuarios/{uid}`: `fcmTokens`, `municipioElegido`, `tipo`).
- `vecinoEligeMunicipio` copia el municipio al perfil del vecino. Sin esto el
  panel envía notificaciones, pero no le llegan a nadie.
- Las fotos de reportes se suben a Storage (`municipios/{mid}/reportes/{uid}/`).
  Mientras las reglas no estén arriba, la app las sigue mandando dentro del
  reporte, como antes.

## 2. SMS real (plan Blaze)

1. Pasar el proyecto a Blaze y ponerle un **límite de presupuesto** (cada SMS
   cuesta).
2. Authentication → Método de acceso → activar **Teléfono**.
3. Agregar `ACCESO=sms` a `mobile_app/.env` y volver a compilar.

El esquema de URL de iOS ya está en `Info.plist`. Funciona con la cuenta gratuita
de Apple: Firebase verifica con reCAPTCHA en vez de una notificación silenciosa.

## 3. qboard.mx

Archivos nuevos o cambiados:
- `utils/pago_sin_completar.php` (nuevo)
- `api/menu/cancelar.php` (nuevo): «Ya no lo quiero» de la app
- `cron/cancelar_pagos_sin_completar.php` (nuevo)
- `api/menu/tarjeta.php`: no cobra un pedido que ya se canceló

Programar el cron cada 5 minutos:

```
*/5 * * * * php /var/www/html/cron/cancelar_pagos_sin_completar.php
```

Antes de subir, probar con un pedido de prueba con tarjeta que no se paga: a
los 30 minutos debe quedar cancelado y el inventario debe regresar.

## 4. Apple Developer (cuando haya pago de la administración)

99 USD al año. Sin esto la app vence cada 7 días en el iPhone, no llegan
notificaciones push en iOS y no se puede publicar.

1. Comprar la cuenta (de preferencia como organización, con D-U-N-S, por si
   Apple pide que una app de gobierno la publique una empresa).
2. Cambiar el identificador a `mx.nodex.app` (sirve para varios municipios).
3. Xcode → Runner → Signing & Capabilities: agregar **Push Notifications** y
   **Background Modes → Remote notifications**.
4. Crear una llave APNs (.p8) en developer.apple.com y subirla en Firebase →
   Configuración → Cloud Messaging.

El código de las notificaciones push ya está en la app (`nucleo/servicios/push.dart`).

## 5. Android

1. Instalar Android Studio (trae el SDK).
2. Firebase → agregar una app Android `mx.miteocal.app` (o `mx.nodex.app`) y
   poner su id en `.env` como `FIREBASE_APP_ID_ANDROID=1:…:android:…`.
3. Generar la llave de firma (ver `android/FIRMA.md`) y registrar sus huellas
   SHA-1 y SHA-256 en Firebase (las necesita el SMS).
4. Probar en un Android de gama media: así es el teléfono de la mayoría.
5. Cuenta de Google Play: 25 USD, una sola vez.

En Android las notificaciones push funcionan sin pagar nada más.

## 6. Datos de Teocaltiche (los da el ayuntamiento)

- Colonias, con su centro en el mapa
- Rutas y horarios del camión de la basura
- Tandeo de agua por colonia y pozo
- Escuelas
- Teléfonos de dependencias y emergencias
- Trámites para paisanos
- Comercios, y cuáles venden por qboard (campo «Tienda en qboard.mx» en el panel)
