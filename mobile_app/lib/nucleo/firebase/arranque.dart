import 'dart:io' show Platform;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'opciones_demo.dart';
import 'opciones_reales.dart';

/// Con `--dart-define=USAR_EMULADORES=true` la app habla con los emuladores
/// locales en vez de con el proyecto real.
const bool usarEmuladores = bool.fromEnvironment(
  'USAR_EMULADORES',
  defaultValue: kDebugMode,
);

/// En el emulador de Android, `localhost` es el propio telefono; el equipo
/// anfitrion se alcanza en 10.0.2.2.
/// App Check: Firebase solo acepta peticiones de la app firmada (App Attest /
/// DeviceCheck en iPhone, Play Integrity en Android). Va apagado por defecto
/// porque requiere registrar la app en la consola (y en iPhone, cuenta de
/// Apple de pago). Se enciende con `--dart-define=APP_CHECK=si`.
const bool usarAppCheck =
    String.fromEnvironment('APP_CHECK', defaultValue: 'no') == 'si';

String get _anfitrion {
  if (kIsWeb) return 'localhost';
  return Platform.isAndroid ? '10.0.2.2' : 'localhost';
}

Future<void> arrancarFirebase() async {
  await Firebase.initializeApp(
    options: usarEmuladores ? OpcionesDemo.valores : OpcionesReales.valores,
  );

  if (usarEmuladores) {
    FirebaseFirestore.instance.useFirestoreEmulator(_anfitrion, 8080);
    return;
  }
  if (kIsWeb) return;

  if (usarAppCheck) {
    try {
      await FirebaseAppCheck.instance.activate(
        providerApple: const AppleAppAttestWithDeviceCheckFallbackProvider(),
        providerAndroid: const AndroidPlayIntegrityProvider(),
      );
    } catch (e) {
      debugPrint('App Check no se pudo activar: $e');
    }
  }
  await _vigilarErrores();
}

/// Crashlytics: los cierres y errores de la app llegan a la consola de
/// Firebase con el modelo del teléfono y la versión. En depuración no envía.
Future<void> _vigilarErrores() async {
  final c = FirebaseCrashlytics.instance;
  await c.setCrashlyticsCollectionEnabled(!kDebugMode);
  final anterior = FlutterError.onError;
  FlutterError.onError = (detalles) {
    anterior?.call(detalles);
    c.recordFlutterFatalError(detalles);
  };
  PlatformDispatcher.instance.onError = (error, pila) {
    c.recordError(error, pila, fatal: true);
    return true;
  };
}
