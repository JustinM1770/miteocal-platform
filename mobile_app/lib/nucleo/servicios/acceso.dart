import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';

import 'paises.dart';

/// Cómo entra el vecino:
///
///   (nada)                       → demo: cualquier código de 4 dígitos
///   --dart-define=ACCESO=sms     → código real por SMS (Firebase Auth)
///
/// El SMS necesita el plan Blaze y el esquema de URL en iOS; los pasos están
/// en mobile_app/README.md.
const bool accesoPorSms = String.fromEnvironment('ACCESO') == 'sms';

/// Algo que el vecino puede leer y corregir.
class ErrorAcceso implements Exception {
  const ErrorAcceso(this.mensaje);
  final String mensaje;
}

/// Verifica el teléfono con un SMS. Quien ya reportó con sesión anónima
/// conserva su uid (y sus reportes); quien regresa recupera los suyos.
class AccesoSms {
  AccesoSms({this.antesDeCambiarCuenta});

  /// Si el teléfono ya tenía cuenta, se llama con la sesión anónima todavía
  /// activa, antes de entrar a la otra (ver Repositorio.anotarTelefonoEnReportes).
  final Future<void> Function(String telefono)? antesDeCambiarCuenta;

  String? _verificacion;
  int? _reenvio;
  String? _telefono;

  /// Manda el código a [telefono] (10 dígitos de México, o «+lada…»). En Android a veces se
  /// verifica solo: entonces regresa true y ya no hay que escribirlo.
  Future<bool> enviar(String telefono) {
    final listo = Completer<bool>();
    _telefono = telefonoInternacional(telefono);
    FirebaseAuth.instance
        .verifyPhoneNumber(
          phoneNumber: telefonoInternacional(telefono),
          forceResendingToken: _reenvio,
          verificationCompleted: (credencial) async {
            try {
              await _entrar(credencial);
              if (!listo.isCompleted) listo.complete(true);
            } on FirebaseAuthException catch (e) {
              if (!listo.isCompleted) listo.completeError(_traducir(e));
            }
          },
          verificationFailed: (e) {
            if (!listo.isCompleted) listo.completeError(_traducir(e));
          },
          codeSent: (id, reenvio) {
            _verificacion = id;
            _reenvio = reenvio;
            if (!listo.isCompleted) listo.complete(false);
          },
          codeAutoRetrievalTimeout: (id) => _verificacion = id,
        )
        .catchError((Object _) {
          if (!listo.isCompleted) {
            listo.completeError(
              const ErrorAcceso('No pudimos enviar el código.'),
            );
          }
        });
    return listo.future;
  }

  Future<void> verificar(String codigo) async {
    final id = _verificacion;
    if (id == null) throw const ErrorAcceso('Pide un código nuevo.');
    try {
      await _entrar(
        PhoneAuthProvider.credential(verificationId: id, smsCode: codigo),
      );
    } on FirebaseAuthException catch (e) {
      throw _traducir(e);
    }
  }

  Future<void> _entrar(AuthCredential credencial) async {
    final auth = FirebaseAuth.instance;
    final actual = auth.currentUser;
    if (actual == null || !actual.isAnonymous) {
      await auth.signInWithCredential(credencial);
      return;
    }
    try {
      await actual.linkWithCredential(credencial);
    } on FirebaseAuthException catch (e) {
      // Ese teléfono ya tiene cuenta: se entra a ella
      if (e.code != 'credential-already-in-use') rethrow;
      final tel = _telefono;
      if (tel != null) {
        try {
          await antesDeCambiarCuenta?.call(tel);
        } catch (_) {
          // Sin red: los reportes anónimos quedan con su uid; se entra igual
        }
      }
      await auth.signInWithCredential(e.credential ?? credencial);
    }
  }

  static ErrorAcceso _traducir(FirebaseAuthException e) =>
      ErrorAcceso(switch (e.code) {
        'invalid-verification-code' => 'Ese código no es. Revísalo.',
        'session-expired' => 'El código venció. Pide uno nuevo.',
        'invalid-phone-number' => 'Ese teléfono no es válido.',
        'too-many-requests' => 'Demasiados intentos. Prueba más tarde.',
        'network-request-failed' => 'Sin conexión. Intenta de nuevo.',
        _ => 'No pudimos verificar tu teléfono. Intenta de nuevo.',
      });
}
