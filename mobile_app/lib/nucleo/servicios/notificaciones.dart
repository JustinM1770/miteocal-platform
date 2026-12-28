import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../datos/modelos/aviso.dart';
import '../../datos/modelos/reporte.dart';
import 'push.dart';

/// Notificaciones LOCALES: la app escucha los avisos que publica el panel y,
/// cuando llega uno nuevo para la colonia del vecino, lo muestra como
/// notificación del sistema.
///
/// No usa APNs/FCM: funciona con la cuenta gratuita de Apple, pero solo
/// mientras la app está abierta o recién pasó a segundo plano. Las push de
/// verdad (con la app cerrada) requieren Apple Developer de pago y un
/// servidor que las envíe.
class Notificaciones {
  Notificaciones._();
  static final instancia = Notificaciones._();

  final _plugin = FlutterLocalNotificationsPlugin();
  final _toques = StreamController<String>.broadcast();
  bool _listo = false;
  StreamSubscription<List<Aviso>>? _sub;
  final _porId = <String, Aviso>{};

  StreamSubscription<List<Reporte>>? _subReportes;

  static const _claveVistos = 'avisos_vistos';
  static const _claveAvances = 'reportes_avance';
  static const _claveSilenciados = 'avisos_silenciados';
  static const _claveRecordatorios = 'recordatorios';

  /// Claves de [quiere] que no son un [Servicio].
  static const claveCamion = 'camion';
  static const claveReportes = 'reportes';

  /// Prefijo del payload cuando la notificación es de un reporte.
  static const prefijoReporte = 'reporte:';

  /// Lo que el vecino apagó en Mi perfil → Notificaciones.
  Set<String> _silenciados = {};

  /// Recordatorios programados (id del evento).
  Set<String> _recordatorios = {};
  bool tieneRecordatorio(String id) => _recordatorios.contains(id);

  bool quiere(String clave) => !_silenciados.contains(clave);

  Future<void> cargarPreferencias() async {
    final prefs = await SharedPreferences.getInstance();
    _silenciados = {...prefs.getStringList(_claveSilenciados) ?? const []};
    _recordatorios = {...prefs.getStringList(_claveRecordatorios) ?? const []};
  }

  /// Lo que el vecino apagó (también lo respeta el servidor en las push).
  List<String> get silenciados => _silenciados.toList();

  Future<void> preferir(String clave, bool quiere) async {
    quiere ? _silenciados.remove(clave) : _silenciados.add(clave);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_claveSilenciados, _silenciados.toList());
    unawaited(Push.instancia.actualizarSilenciados(_silenciados));
  }

  /// Programa una notificación local para [cuando] (hora del teléfono). Se
  /// programa en UTC para no depender de la base de zonas horarias. Devuelve
  /// false si ya pasó o si el sistema no deja programarla.
  Future<bool> recordar(
    String id, {
    required DateTime cuando,
    required String titulo,
    required String cuerpo,
  }) async {
    if (!cuando.isAfter(DateTime.now())) return false;
    if (_listo) {
      await pedirPermiso();
      try {
        await _plugin.zonedSchedule(
          id: id.hashCode & 0x7fffffff,
          scheduledDate: tz.TZDateTime.from(cuando.toUtc(), tz.UTC),
          title: titulo,
          body: cuerpo,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentSound: true,
            ),
            android: AndroidNotificationDetails(
              'recordatorios',
              'Recordatorios',
              channelDescription: 'Eventos que pediste que te recordemos',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
        );
      } catch (e) {
        debugPrint('No se pudo programar el recordatorio: $e');
        return false;
      }
    }
    _recordatorios.add(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_claveRecordatorios, _recordatorios.toList());
    return true;
  }

  Future<void> noRecordar(String id) async {
    if (_listo) await _plugin.cancel(id: id.hashCode & 0x7fffffff);
    _recordatorios.remove(id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_claveRecordatorios, _recordatorios.toList());
  }

  /// Id del aviso que el vecino tocó en una notificación.
  Stream<String> get toques => _toques.stream;

  /// Como si el vecino tocara una notificación con este payload (las push
  /// entran por aquí para abrir la misma pantalla).
  void tocar(String payload) => _toques.add(payload);
  Aviso? aviso(String id) => _porId[id];

  Future<void> iniciar() async {
    await cargarPreferencias();
    if (_listo || kIsWeb) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          iOS: DarwinInitializationSettings(),
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload != null) _toques.add(r.payload!);
        },
      );
      _listo = true;
    } catch (e) {
      debugPrint('No se pudieron iniciar las notificaciones: $e');
    }
  }

  /// Muestra el aviso del sistema (si aún no se decidió). Devuelve si quedó
  /// permitido.
  Future<bool> pedirPermiso() async {
    if (!_listo) return false;
    final ios = await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    final android = await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    return ios ?? android ?? false;
  }

  /// Si el vecino ya dio permiso, sin preguntarle.
  Future<bool> permitidas() async {
    if (!_listo) return false;
    try {
      final ios = await _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.checkPermissions();
      if (ios != null) return ios.isEnabled;
      final android = await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.areNotificationsEnabled();
      return android ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Escucha los avisos y notifica los nuevos de la colonia del vecino. La
  /// primera vez solo los marca como vistos, para no llenar la pantalla con
  /// todo lo que ya estaba publicado.
  Future<void> escuchar(
    Stream<List<Aviso>> avisos,
    String? colonia, {
    String? pozo,
  }) async {
    await _sub?.cancel();
    final prefs = await SharedPreferences.getInstance();
    final yaHabia = prefs.containsKey(_claveVistos);
    final vistos = {...prefs.getStringList(_claveVistos) ?? const <String>[]};
    // Con push, lo que se publicó con la app cerrada ya le llegó por ahí: la
    // primera consulta solo marca como visto, para no repetirlo.
    final conPush = prefs.getBool(Push.clavePushActivo) ?? false;
    var primera = !yaHabia || conPush;
    _sub = avisos.listen((lista) async {
      for (final a in lista) {
        _porId[a.id] = a;
      }
      final nuevos = lista
          .where(
            (a) =>
                a.esPara(colonia, pozoVecino: pozo) && !vistos.contains(a.id),
          )
          .toList();
      vistos.addAll(lista.map((a) => a.id));
      await prefs.setStringList(_claveVistos, vistos.toList());
      if (primera) {
        primera = false;
        return;
      }
      // Con push y la app en segundo plano, el aviso llega por push: no doble
      if (conPush &&
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      // Las alertas de Protección Civil no se pueden silenciar
      for (final a
          in nuevos
              .where((a) => a.esAlerta || quiere(a.servicio.name))
              .take(3)) {
        await mostrar(a);
      }
    }, onError: (Object e) => debugPrint('Avisos no disponibles: $e'));
  }

  Future<void> mostrar(Aviso a) async {
    if (!_listo) return;
    if (a.esAlerta) return _alerta(a);
    await _plugin.show(
      id: a.id.hashCode & 0x7fffffff,
      title: '${a.servicio.nombre} · ${a.titulo}',
      body: [a.mensaje, a.vigencia].where((x) => x.isNotEmpty).join(' · '),
      payload: a.id,
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
        android: AndroidNotificationDetails(
          'avisos',
          'Avisos del municipio',
          channelDescription: 'Agua, basura, cierres viales y escuelas',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  /// Alerta de Protección Civil: canal propio de máxima importancia y, en
  /// iPhone, «sensible al tiempo» (atraviesa los modos de concentración si
  /// el vecino lo permite). Las alertas críticas que suenan en silencio
  /// requieren un permiso especial de Apple.
  Future<void> _alerta(Aviso a) async {
    final cabeza = [a.nivel ?? 'Alerta', a.riesgo].whereType<String>();
    await _plugin.show(
      id: a.id.hashCode & 0x7fffffff,
      title: '${cabeza.join(' · ')} · ${a.titulo}',
      body: [
        a.mensaje,
        a.recomendacion,
      ].whereType<String>().where((x) => x.isNotEmpty).join(' '),
      payload: a.id,
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
          interruptionLevel: InterruptionLevel.timeSensitive,
        ),
        android: AndroidNotificationDetails(
          'alertas',
          'Protección Civil',
          channelDescription: 'Alertas de riesgo en tu municipio',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
        ),
      ),
    );
  }

  /// Avisa cuando el municipio mueve o responde un reporte del vecino. Un
  /// reporte que no se había visto solo se anota.
  Future<void> escucharReportes(Stream<List<Reporte>> reportes) async {
    await _subReportes?.cancel();
    final prefs = await SharedPreferences.getInstance();
    final avances = <String, dynamic>{
      ...jsonDecode(prefs.getString(_claveAvances) ?? '{}') as Map,
    };
    _subReportes = reportes.listen((lista) async {
      final movidos = <Reporte>[];
      for (final r in lista) {
        final avance = '${r.estado}|${r.historial.length}';
        final antes = avances[r.id];
        if (antes != null && antes != avance) movidos.add(r);
        avances[r.id] = avance;
      }
      await prefs.setString(_claveAvances, jsonEncode(avances));
      if (!quiere(claveReportes)) return;
      for (final r in movidos.take(3)) {
        await _avanceReporte(r);
      }
    }, onError: (Object e) => debugPrint('Reportes no disponibles: $e'));
  }

  Future<void> _avanceReporte(Reporte r) async {
    if (!_listo) return;
    await _plugin.show(
      id: r.id.hashCode & 0x7fffffff,
      title: '${r.tipo.etiqueta} · ${r.avance.etiqueta}',
      body: r.respuesta ?? 'Tu reporte ${r.folio} tiene novedades.',
      payload: '$prefijoReporte${r.id}',
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
        android: AndroidNotificationDetails(
          'reportes',
          'Mis reportes',
          channelDescription: 'Cuando el municipio responde tu reporte',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  /// "El camión llega en 5 minutos" (camión simulado de la entrega).
  Future<void> camionCerca(String horaLlegada, String calle) async {
    if (!_listo || !quiere(claveCamion)) return;
    await _plugin.show(
      id: 5005,
      title: 'Basura · El camión llega en 5 minutos',
      body: 'Va por $calle. Saca tu basura, pasa ~$horaLlegada.',
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
        android: AndroidNotificationDetails(
          'camion',
          'Camión de basura',
          channelDescription: 'Aviso antes de que pase el camión',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  /// Un reporte que salió sin señal y el servidor rechazó después (la app
  /// ya le había dicho «enviado»): que no se quede creyendo que llegó.
  Future<void> reporteNoEnviado(String folio) async {
    if (!_listo) return;
    await _plugin.show(
      id: 5006,
      title: 'Tu reporte $folio no se pudo enviar',
      body: 'Ábrelo de nuevo en Servicios y vuelve a mandarlo.',
      payload: '$prefijoReporte$folio',
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentSound: true,
        ),
        android: AndroidNotificationDetails(
          'reportes',
          'Tus reportes',
          channelDescription: 'Cambios en los reportes que enviaste',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  /// Para probar desde la app: muestra el aviso como si acabara de llegar.
  Future<void> probar(Aviso a) => mostrar(a);

  /// Deja de escuchar avisos (al cerrar la sesión o la pantalla principal).
  Future<void> detener() async {
    await _sub?.cancel();
    await _subReportes?.cancel();
  }

  /// Al cerrar sesión: nada del vecino anterior se queda en memoria.
  Future<void> olvidar() async {
    _silenciados = {};
    _porId.clear();
    await detener();
  }
}

/// Llave del navegador raíz, para abrir un aviso al tocar su notificación.
final llaveNavegador = GlobalKey<NavigatorState>();
