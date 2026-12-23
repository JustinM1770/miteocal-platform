import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Configuración del proyecto real (miteocal). Los valores llegan por
/// `--dart-define-from-file=.env` para no versionarlos; ver mobile_app/README.md.
class OpcionesReales {
  const OpcionesReales._();

  static const _apiKey = String.fromEnvironment('FIREBASE_API_KEY');

  /// Sin .env la app se queda en modo demo en vez de tronar.
  static bool get configuradas => _apiKey.isNotEmpty;

  /// Cada plataforma es una «app» distinta en Firebase: iOS usa
  /// FIREBASE_APP_ID (…:ios:…) y Android FIREBASE_APP_ID_ANDROID (…:android:…).
  /// Las push de Android no llegan con el id de iOS.
  static const _appIdIos = String.fromEnvironment('FIREBASE_APP_ID');
  static const _appIdAndroid = String.fromEnvironment('FIREBASE_APP_ID_ANDROID');

  // Todos como const: String.fromEnvironment solo lee el .env al compilar;
  // llamado en tiempo de ejecución (dentro del getter) regresa vacío.
  static const _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: 'miteocal',
  );
  static const _bucket = String.fromEnvironment('FIREBASE_BUCKET');

  static FirebaseOptions get valores => FirebaseOptions(
    apiKey: _apiKey,
    appId:
        defaultTargetPlatform == TargetPlatform.android &&
            _appIdAndroid.isNotEmpty
        ? _appIdAndroid
        : _appIdIos,
    messagingSenderId: _senderId,
    projectId: _projectId,
    storageBucket: _bucket,
    iosBundleId: 'mx.miteocal.app',
  );
}
