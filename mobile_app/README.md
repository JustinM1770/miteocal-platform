# mobile_app — MiTeocal

App ciudadana de MiTeocal (Flutter, iOS y Android). Diseño:
[Figma · MiTeocal — Prototipo v1](https://www.figma.com/design/6YEhEL4EGCltEQod7LzVza/MiTeocal-%E2%80%94-Prototipo-v1).
Cada pantalla del código indica el número de pantalla del Figma que calca (`/// 04 · Servicios`).

## Correrla

```bash
cd mobile_app
flutter pub get
flutter devices                # ver tu celular o emulador
flutter run                    # modo demo: datos de ejemplo, sin Firebase
```

**Mapas (Mapbox):** copia `.env.example` como `.env`, pon el token público (`pk.…`, el mismo del
panel) y corre `flutter run --dart-define-from-file=.env`. Sin token, los mapas muestran la
ilustración del Figma. El `.env` no se sube al repo.

- **Modo demo (por defecto).** Datos de Teocaltiche en memoria (`lib/datos/repositorio_demo.dart`).
  No necesitas acceso a Firebase para trabajar en las pantallas.
- **Modo Firebase.** `flutter run --dart-define=FUENTE=firebase`. Requiere `firebase_options.dart`
  (lo genera `flutterfire configure`; **no** se sube al repo).
- **Entrar con SMS.** Por defecto el registro es de demostración (cualquier código de 4 dígitos).
  `--dart-define=ACCESO=sms` manda un código real. Antes hay que: pasar Firebase a Blaze (cada SMS
  cuesta), habilitar «Teléfono» en Authentication, agregar en `ios/Runner/Info.plist` el esquema
  de URL `app-` + `FIREBASE_APP_ID` con guiones en vez de dos puntos, y registrar las huellas SHA
  de Android. Sin el esquema de URL la app se cierra en iPhone al pedir el código.
- **Otro municipio.** `--dart-define=MUNICIPIO_ID=villa-hidalgo`. La app no tiene nada amarrado
  a Teocaltiche: nombre, colores, colonias y módulos salen de los datos.

En iPhone la primera compilación tarda (CocoaPods). Si falla con "specs repository is too
out-of-date": `cd ios && pod install --repo-update`.

## Cómo está organizada

```
lib/
  main.dart                     elige la fuente (demo/firebase) y monta los Providers
  datos/
    repositorio.dart            interfaz: TODO lo que la app lee o escribe pasa por aquí
    repositorio_demo.dart       datos de ejemplo
    repositorio_firestore.dart  municipios/{municipioId}/... (misma forma que el panel)
    sesion.dart                 perfil del vecino (se guarda en el teléfono)
    modelos/                    Municipio, EstadoAgua, Colonia, Perfil, Reporte, Noticia, ...
  navegacion/                   barra de 4 pestañas (Pestanas permite saltar entre ellas)
  nucleo/
    tema/                       colores, tipografía (Inter) y medidas del Figma
    widgets/                    botones, campos, hoja de colonias
    servicios/ubicacion.dart    GPS y colonia más cercana
  pantallas/
    registro/                   09 Bienvenida → 10 Registro → 11 SMS → 12 Colonia
    inicio_pagina.dart          01 Inicio (+ 07 selector de colonia)
    servicios_pagina.dart       04 Servicios (+ 08 reporte enviado)
    noticias_pagina.dart        02 — pendiente
    comercio_pagina.dart        03 — pendiente
```

Reglas para no romper nada:

1. Las pantallas **solo** hablan con `Repositorio` (`context.read<Repositorio>()`), nunca con
   Firestore directo. Si necesitas un dato nuevo, agrégalo a la interfaz y a **las dos**
   implementaciones (demo y Firestore).
2. Los valores que escribe la app (`tipo: 'bache'`, `estado: 'recibido'`...) son los mismos que
   lee el panel (`panel_nodex/lib/datos.ts`). No los cambies sin cambiar el panel.
3. Colores, tipografía y medidas salen de `nucleo/tema`. Nada de `Color(0xFF...)` sueltos.
4. Antes de subir: `flutter analyze` sin avisos y `flutter test` en verde.

## Qué ya funciona (modo demo)

Las 16 pantallas del Figma:

- **Registro (09–12):** con GPS y elección de colonia.
- **01 Inicio:** agua del día (abre 13), "Tu municipio" con los módulos contratados, noticias y accesos.
- **02 Noticias:** filtros por categoría, nota completa, avisos parroquiales y esquelas.
- **03 Comercio:** buscador, filtros, WhatsApp, bolsa de trabajo y clasificados.
- **04 Servicios:** reporte ciudadano con foto, GPS y folio (08); directorio de emergencia.
- **05 Feria:** programa real 2026 (30 oct – 12 nov), plaza / plaza de toros, votación de
  Srita. Teocaltiche y Miss Chiquitita (un voto por vecino), compra simulada con pase QR que valida
  el escáner del panel (`MITEOCAL1|municipio|folio|pagoId`).
- **06 Paisanos:** transmisión, trámites a distancia y negocios que envían a la familia.
- **07 Selector de colonia**.
- **13 Agua:** estado, bitácora del día y cortes programados.
- **14 Basura en vivo:** mapa ilustrado con el camión, llegada estimada y días de recolección.
- **15 Cierres y obras:** mapa, filtros y ruta alterna.
- **16 Escuelas:** seguir planteles (se guarda en el teléfono) y sus avisos.

Los nombres de negocios, escuelas y personas del demo son **inventados**, salvo el programa de la
feria y las candidatas, que dio el municipio. Precios y horarios de la Plaza de Toros: por confirmar.

## Pendiente (para repartir)

| Tarea | Dónde |
|---|---|
| Firebase Auth con números de prueba (sin SMS reales) | 10, 11 |
| Ubicación real del camión (GPS de la unidad) | 14 |
| Notificaciones push (FCM) para los interruptores "Avísame" | 13, 14, 16 |
| "Mis reportes" con su estado | — |
| Colecciones del panel que faltan: esquelas, vacantes, clasificados, escuelas, rutas | Firestore |
| Empaquetar Inter en `assets/` | — |

Con Firebase en el plan gratis (Spark) no hay Storage ni Cloud Functions: la foto viaja
reducida dentro del documento del reporte, y lo que necesite servidor (asignar el municipio al
vecino, clasificar la foto con IA) va en rutas del panel en Vercel.

## Mapas 3D

iPhone y Android usan el SDK nativo de Mapbox (`mapa_3d.dart`); si el teléfono no puede con él,
`mapa.dart` cambia solo al mapa plano. En iPhone el SDK se instala con Swift Package Manager, así
que `cloud_firestore`, `firebase_auth` y `firebase_core` deben pedir la misma versión del SDK de
Firebase: actualízalos siempre juntos (`flutter pub upgrade cloud_firestore firebase_auth firebase_core`).

## Publicar desde la app

El vecino manda una propuesta (`municipios/{id}/propuestas`), el municipio la revisa en el panel
(Vecinos → Por publicar) y ahí se publica. Necesita las reglas de `backend/firestore.rules` desplegadas.

## Primera vez: arranque, bienvenida, cuenta y permisos

- **Arranque**: continúa el splash nativo; el logo respira, se acerca y la app aparece detrás (`nucleo/widgets/arranque_animado.dart`). Con «Reducir movimiento» no se anima.
- **Bienvenida**: cuatro láminas que avanzan solas, como historias; los botones están siempre abajo. Ya no lleva el logo de la administración, solo Nodex y el nombre del municipio.
- **Ya tengo cuenta**: teléfono → código → «Hola de nuevo». Por ahora las cuentas se guardan en el teléfono (`Sesion.buscarCuenta`) y sobreviven a «Cerrar sesión»; «Eliminar mi cuenta» las borra. Con `ACCESO=sms` el código llega de verdad.
- **Permisos**: antes del aviso del sistema se explica para qué son las notificaciones y la ubicación. Si el vecino elige «Ahora no», la app no vuelve a preguntar sola.
- **Sin conexión**: una pastilla sobre las pestañas avisa que se muestra lo último guardado. Los errores de carga ya no se ven como «no hay nada»: dicen que no se pudo y ofrecen reintentar.
- **Acerca de** (Mi perfil): versión, municipio, aviso de privacidad y licencias. La versión debe coincidir con `pubspec.yaml` (lo revisa `test/arranque_test.dart`).
- **Modo presentación**: siete toques a la versión en «Acerca de» cambian a los datos de ejemplo aunque la app esté conectada a Firebase. Mientras está prendido aparece en Mi perfil para apagarlo.

## Protección Civil, encuestas y ley seca

- **Alertas de Protección Civil**: el panel publica el tipo `alerta` (Servicios → Protección Civil). En la app salen arriba de Inicio (naranja si es «Aviso», rojo si es «Alerta» o «Emergencia») y como notificación de máxima prioridad que el vecino no puede silenciar. En iPhone van como «sensibles al tiempo»; las alertas críticas que suenan en modo silencio requieren un permiso especial de Apple.
- **Encuestas**: el panel las crea (Vecinos → Encuestas). La app muestra la abierta en Inicio; un voto por teléfono (`encuestas/{id}/votos/{uid}`). Solo el personal ve los resultados.
- **Ley seca**: si el panel la activa (`config/leySeca`), Comercio lo avisa y los negocios con licencia de alcohol lo dicen en su página. Antes de abrir la tienda en línea de un negocio que vende alcohol se pide confirmar la mayoría de edad (una vez).
- **Recordatorios**: «Avísame 1 hora antes» en los eventos de la feria programa una notificación local. Los interruptores de agua y basura y las escuelas silenciadas se guardan entre sesiones.

## Crashlytics y App Check

- Crashlytics se activa solo con `FUENTE=firebase` y fuera de modo depuración.
- App Check va **apagado**. Para encenderlo: registrar la app en Firebase → App Check (App Attest / DeviceCheck en iPhone, Play Integrity en Android), compilar con `--dart-define=APP_CHECK=si` y, cuando las métricas muestren que todo pasa, activar la verificación obligatoria en la consola. App Attest requiere cuenta de Apple Developer de pago.

## Widgets de la pantalla de inicio

Tres widgets: **Hoy en mi colonia** (agua + basura, o la alerta si hay), **Basura** (qué día pasa el camión) y **Protección Civil**.

- **iPhone** (`ios/NodexWidgets`, iOS 17+): el widget lee lo público de Firestore por su cuenta y se actualiza cada 15–30 min y a medianoche. La colonia se elige manteniendo presionado el widget → *Editar widget*. Con la cuenta gratuita de Apple no se pueden usar App Groups (compartir datos con la app); con la de pago, el widget podría tomar la colonia de la app automáticamente. El municipio y el proyecto de Firebase van en `ios/NodexWidgets/Info.plist` (`NodexMunicipio`, `NodexProyecto`). También hay versiones para la pantalla de bloqueo (Basura y Protección Civil).
- **Android** (`android/.../widgets/Widgets.kt`): la app les deja un resumen (`lib/nucleo/servicios/widgets_inicio.dart`) y los redibuja cuando algo cambia. El día de la basura se recalcula solo.
- **Firma en iPhone**: el widget es una extensión con su propio identificador (`mx.miteocal.app.NodexWidgets`). Xcode necesita tu cuenta de Apple en *Xcode → Settings → Accounts* para crear su perfil.
