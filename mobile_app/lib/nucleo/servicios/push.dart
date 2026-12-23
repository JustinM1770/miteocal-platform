import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../datos/modelos/perfil.dart';

/// Notificaciones push (con la app cerrada), por Firebase Cloud Messaging.
///
/// Quién recibe qué lo decide el servidor (backend/functions, `enviar`): busca
/// en usuarios/{uid} a los vecinos del municipio y de la colonia del aviso y
/// les manda a sus `fcmTokens`. Aquí solo se registra el teléfono:
///
///   usuarios/{uid} = { nombre, telefono, colonia (nombre, como la guarda el
///   panel), tipo: 'local' | 'paisano', municipioElegido, fcmTokens[] }
///
/// `municipioId` no lo puede escribir el teléfono (reglas): la función
/// `vecinoEligeMunicipio` lo copia de `municipioElegido` si el municipio existe.
///
/// Con la app abierta no se muestra nada aquí: los avisos ya los muestra
/// [Notificaciones] desde la consulta en vivo. Para que no salgan repetidos,
/// cuando este teléfono ya recibe push ([clavePushActivo]) Notificaciones no
/// repite al abrir la app lo que llegó con ella cerrada.
///
/// Permiso: aquí NO se pide. Lo pide la pantalla de permisos del registro (o
/// el vecino desde su perfil); si dijo «Ahora no», el teléfono se registra
/// igual y el sistema simplemente no muestra las push hasta que lo permita.
///
/// `silenciados`: lo que el vecino apagó en Mi perfil → Notificaciones; el
/// servidor no le manda push de eso (Protección Civil no se puede apagar).
///
/// iOS necesita la cuenta de pago de Apple Developer (capacidad Push y llave
/// APNs en Firebase); sin eso [FirebaseMessaging.getToken] falla y la app
/// sigue con las notificaciones locales, sin romperse.
class Push {
  Push._();
  static final instancia = Push._();

  final _toques = StreamController<Map<String, dynamic>>.broadcast();

  /// Lo que trae `data` cada notificación que el vecino toca:
  /// { municipioId, origen: 'publicaciones' | 'reportes', id }.
  Stream<Map<String, dynamic>> get toques => _toques.stream;

  /// SharedPreferences: true cuando este teléfono ya tiene token de push.
  static const clavePushActivo = 'push_activo';

  bool _iniciado = false;
  StreamSubscription<String>? _refresco;
  String? _tokenGuardado;

  // Lo último que se registró: el token se puede renovar después (y el
  // vecino pudo cambiar de colonia mientras), así que se guarda con esto.
  Perfil? _perfil;
  String? _municipioId;
  String? _colonia;
  List<String> _silenciados = const [];

  /// Llamar ya con Firebase arrancado y el vecino registrado. Se puede
  /// llamar otra vez (al cambiar de colonia) para actualizar el perfil.
  Future<void> registrar({
    required Perfil perfil,
    required String municipioId,
    required String? coloniaNombre,
    List<String> silenciados = const [],
  }) async {
    if (kIsWeb) return;
    _perfil = perfil;
    _municipioId = municipioId;
    _colonia = coloniaNombre;
    _silenciados = [...silenciados];
    try {
      final fcm = FirebaseMessaging.instance;
      if (!_iniciado) {
        _iniciado = true;
        FirebaseMessaging.onMessageOpenedApp.listen((m) => _toques.add(m.data));
        final inicial = await fcm.getInitialMessage();
        if (inicial != null) {
          // Se abrió la app tocando la notificación: esperar a que haya pantalla
          Timer(const Duration(milliseconds: 600), () => _toques.add(inicial.data));
        }
      }
      final token = await fcm.getToken();
      await _guardar(token);
      _refresco ??= fcm.onTokenRefresh.listen(_guardar);
    } catch (e) {
      // Sin APNs (iOS con cuenta gratuita) o sin señal: la app sigue igual
      // con las notificaciones locales.
      debugPrint('Push no disponible: $e');
    }
  }

  /// El vecino cambió lo que quiere recibir (Mi perfil → Notificaciones).
  Future<void> actualizarSilenciados(Iterable<String> silenciados) async {
    _silenciados = [...silenciados];
    if (kIsWeb || _perfil == null) return;
    try {
      await _guardar(null);
    } catch (e) {
      debugPrint('No se guardaron las preferencias de push: $e');
    }
  }

  Future<void> _guardar(String? token) async {
    final perfil = _perfil;
    final municipioId = _municipioId;
    if (perfil == null || municipioId == null) return;
    final usuario = FirebaseAuth.instance.currentUser ??
        (await FirebaseAuth.instance.signInAnonymously()).user;
    if (usuario == null) return;
    final ref = FirebaseFirestore.instance.doc('usuarios/${usuario.uid}');
    await ref.set({
      'nombre': perfil.nombre,
      'telefono': perfil.telefono,
      'colonia': ?_colonia,
      'tipo': perfil.vivoFuera ? 'paisano' : 'local',
      'municipioElegido': municipioId,
      'silenciados': _silenciados,
      // Volvió a registrarse (SMS recupera la misma cuenta): ya no está eliminada
      'eliminada': false,
      if (token != null) 'fcmTokens': FieldValue.arrayUnion([token]),
    }, SetOptions(merge: true));
    if (token != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(clavePushActivo, true);
    }
    // Si cambió el token, el viejo ya no sirve
    if (token != null && _tokenGuardado != null && _tokenGuardado != token) {
      await ref.update({
        'fcmTokens': FieldValue.arrayRemove([_tokenGuardado]),
      });
    }
    _tokenGuardado = token ?? _tokenGuardado;
  }

  /// Al cerrar sesión o eliminar la cuenta: que no le sigan llegando.
  Future<void> olvidar() async {
    if (kIsWeb) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final token = _tokenGuardado ?? await FirebaseMessaging.instance.getToken();
      if (uid != null && token != null) {
        await FirebaseFirestore.instance.doc('usuarios/$uid').update({
          'fcmTokens': FieldValue.arrayRemove([token]),
        });
      }
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {}
    _tokenGuardado = null;
    _perfil = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(clavePushActivo);
  }
}
