import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// ¿Hay internet? Pregunta por el servidor de Firestore de vez en cuando
/// (cada 20 s con señal, cada 5 s sin ella) y al volver a la app.
///
/// Sin señal la app sigue mostrando lo último que guardó Firestore; esto
/// solo sirve para decírselo al vecino. Se arranca desde main(): en las
/// pruebas nunca corre y la app se cree conectada.
class Conexion with WidgetsBindingObserver {
  Conexion._();
  static final instancia = Conexion._();

  final enLinea = ValueNotifier<bool>(true);
  Timer? _reloj;
  bool _iniciada = false;

  void iniciar() {
    if (_iniciada || kIsWeb) return;
    _iniciada = true;
    WidgetsBinding.instance.addObserver(this);
    _revisar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _revisar();
    } else if (state == AppLifecycleState.paused) {
      _reloj?.cancel();
    }
  }

  Future<void> _revisar() async {
    _reloj?.cancel();
    bool ok;
    try {
      final r = await InternetAddress.lookup(
        'firestore.googleapis.com',
      ).timeout(const Duration(seconds: 4));
      ok = r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      ok = false;
    }
    enLinea.value = ok;
    _reloj = Timer(Duration(seconds: ok ? 20 : 5), _revisar);
  }
}
