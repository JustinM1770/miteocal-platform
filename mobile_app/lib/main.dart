import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:provider/provider.dart';

import 'datos/modelos/municipio.dart';
import 'datos/repositorio.dart';
import 'datos/repositorio_demo.dart';
import 'datos/repositorio_firestore.dart';
import 'datos/sesion.dart';
import 'navegacion/concha_principal.dart';
import 'navegacion/pestanas.dart';
import 'nucleo/firebase/arranque.dart';
import 'nucleo/firebase/opciones_reales.dart';
import 'nucleo/servicios/conexion.dart';
import 'nucleo/servicios/modo_presentacion.dart';
import 'nucleo/servicios/notificaciones.dart';
import 'nucleo/tema/modo_tema.dart';
import 'nucleo/tema/tema.dart';
import 'nucleo/widgets/arranque_animado.dart';
import 'pantallas/registro/flujo_registro.dart';

/// De donde salen los datos:
///
///   flutter run                              → demo (sin Firebase)
///   flutter run --dart-define=FUENTE=firebase → proyecto real
///
/// El modo demo existe para que el equipo pueda trabajar en las pantallas
/// sin acceso a la consola de Firebase, y para presentar sin depender de
/// internet.
const String fuente = String.fromEnvironment('FUENTE', defaultValue: 'demo');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Geist viene dentro de la app (assets/google_fonts): se ve bien desde la
  // primera vez, aunque no haya datos.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    final ofl = await rootBundle.loadString('assets/google_fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Geist'], ofl);
  });
  // Precarga los shaders de Liquid Glass para que no parpadeen al aparecer
  await LiquidGlassWidgets.initialize();

  final Repositorio repositorio;
  if (fuente == 'firebase' && (usarEmuladores || OpcionesReales.configuradas)) {
    await arrancarFirebase();
    repositorio = RepositorioFirestore();
  } else {
    repositorio = RepositorioDemo();
  }

  final sesion = Sesion();
  await sesion.cargar();
  final modoTema = ModoTema();
  await modoTema.cargar();
  final presentacion = ModoPresentacion();
  await presentacion.cargar();

  repositorio.cambiarMunicipio(municipioId);
  // Los datos de ejemplo solo se crean si alguien prende el modo presentación
  Repositorio? demo = repositorio is RepositorioDemo ? repositorio : null;
  Repositorio crearDemo() =>
      demo ??= RepositorioDemo()..cambiarMunicipio(municipioId);

  Conexion.instancia.iniciar();

  runApp(
    LiquidGlassWidgets.wrap(
      // Sin esto el vidrio sigue el brillo del sistema y no el modo elegido
      brightnessResolver: Theme.maybeBrightnessOf,
      child: AppMiTeocal(
        repositorio: repositorio,
        sesion: sesion,
        modoTema: modoTema,
        presentacion: presentacion,
        demo: crearDemo,
        conArranque: true,
      ),
    ),
  );
}

class AppMiTeocal extends StatelessWidget {
  const AppMiTeocal({
    super.key,
    required this.repositorio,
    required this.sesion,
    this.modoTema,
    this.presentacion,
    this.demo,
    this.conArranque = false,
  });

  final Repositorio repositorio;
  final Sesion sesion;

  /// Si está prendido se usan los datos de [demo] en vez de [repositorio].
  final ModoPresentacion? presentacion;
  final Repositorio Function()? demo;

  /// Continúa el splash nativo con el logo animado (no en pruebas).
  final bool conArranque;

  /// Apariencia ya cargada; en pruebas se crea una nueva (modo claro).
  final ModoTema? modoTema;

  @override
  Widget build(BuildContext context) {
    final p = presentacion;
    if (p == null || demo == null) return _app(repositorio);
    return ChangeNotifierProvider<ModoPresentacion>.value(
      value: p,
      child: ListenableBuilder(
        listenable: p,
        builder: (_, _) {
          final repo = p.activo ? demo!() : repositorio;
          // Otra llave: todo se vuelve a armar con los datos nuevos
          return KeyedSubtree(key: ObjectKey(repo), child: _app(repo));
        },
      ),
    );
  }

  Widget _app(Repositorio repositorio) {
    return MultiProvider(
      providers: [
        Provider<Repositorio>.value(value: repositorio),
        ChangeNotifierProvider<Sesion>.value(value: sesion),
        ChangeNotifierProvider<Pestanas>(create: (_) => Pestanas()),
        if (modoTema != null)
          ChangeNotifierProvider<ModoTema>.value(value: modoTema!)
        else
          ChangeNotifierProvider<ModoTema>(create: (_) => ModoTema()),
      ],
      child: StreamBuilder<Municipio?>(
        stream: repositorio.municipio(),
        builder: (context, snap) {
          // Reconstruye el tema al cambiar de apariencia
          context.watch<ModoTema>();
          final m = snap.data;
          final tema = m != null
              ? TemaMiTeocal.claro(
                  primary: m.tema.primary,
                  primarySoft: m.tema.primarySoft,
                  success: m.tema.success,
                  danger: m.tema.danger,
                )
              : TemaMiTeocal.claro();

          return MaterialApp(
            title: m?.nombre ?? 'Nodex',
            debugShowCheckedModeBanner: false,
            navigatorKey: llaveNavegador,
            theme: tema,
            locale: const Locale('es', 'MX'),
            supportedLocales: const [Locale('es', 'MX')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, hijo) => AnnotatedRegion<SystemUiOverlayStyle>(
              value: Colores.oscuro
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark,
              child: ArranqueAnimado(
                activo: conArranque,
                nombre: m?.nombre ?? '',
                child: hijo!,
              ),
            ),
            home: Consumer<Sesion>(
              builder: (context, s, _) {
                return s.registrado
                    ? const ConchaPrincipal()
                    : const FlujoRegistro();
              },
            ),
          );
        },
      ),
    );
  }
}
