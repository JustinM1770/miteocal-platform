import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/nucleo/tema/modo_tema.dart';
import 'package:miteocal/nucleo/tema/tema.dart';
import 'package:miteocal/nucleo/widgets/bento.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Widget `const` que pinta un color neutro: es el caso difícil, porque un
/// widget const no se reconstruye solo cuando cambia su padre.
class _Muestra extends StatelessWidget {
  const _Muestra();

  @override
  Widget build(BuildContext context) => Container(
    key: const Key('muestra'),
    width: 10,
    height: 10,
    color: Colores.fondoTarjeta,
  );
}

class _Contador extends StatefulWidget {
  const _Contador();

  @override
  State<_Contador> createState() => _ContadorState();
}

class _ContadorState extends State<_Contador> {
  int n = 0;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text('n=$n'),
      TextButton(onPressed: () => setState(() => n++), child: const Text('+')),
      Builder(
        builder: (boton) => TextButton(
          onPressed: () => elegirApariencia(boton),
          child: const Text('apariencia'),
        ),
      ),
      const _Muestra(),
    ],
  );
}

Color _colorMuestra(WidgetTester tester) =>
    tester.widget<Container>(find.byKey(const Key('muestra'))).color!;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Colores.oscuro = false;
  });
  tearDown(() => Colores.oscuro = false);

  pruebasTransicion();

  testWidgets('cambia a oscuro en su lugar, sin perder el estado', (
    tester,
  ) async {
    final modo = ModoTema();
    await modo.cargar();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: modo,
        child: const MaterialApp(home: Scaffold(body: _Contador())),
      ),
    );
    expect(_colorMuestra(tester), const Color(0xFFFFFFFF));

    await tester.tap(find.text('+'));
    await tester.pump();
    expect(find.text('n=1'), findsOneWidget);

    await tester.tap(find.text('apariencia'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oscuro'));
    await tester.pumpAndSettle();

    expect(Colores.oscuro, isTrue);
    expect(modo.apariencia, Apariencia.oscuro);
    // El widget const se volvió a pintar con el color oscuro...
    expect(_colorMuestra(tester), const Color(0xFF1A1C20));
    // ...y la pantalla conservó su estado
    expect(find.text('n=1'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('apariencia'), 'oscuro');
  });

  testWidgets('recuerda la apariencia elegida', (tester) async {
    SharedPreferences.setMockInitialValues({'apariencia': 'oscuro'});
    final modo = ModoTema();
    await modo.cargar();
    expect(Colores.oscuro, isTrue);
    expect(Colores.textoPrimario, const Color(0xFFF2F3F5));
  });
}

/// La pantalla nueva crece desde la tarjeta tocada y al regresar se encoge.
void pruebasTransicion() {
  testWidgets('una tarjeta abre su pantalla creciendo desde ella', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: TemaMiTeocal.claro(),
        home: Scaffold(
          body: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsets.all(40),
              child: SizedBox(
                width: 200,
                height: 120,
                child: Bento(
                  alTocar: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const Scaffold(body: Text('detalle')),
                    ),
                  ),
                  child: const Text('tarjeta'),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('tarjeta'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // A medio camino la pantalla nueva está recortada al tamaño de la
    // tarjeta que va creciendo, no a pantalla completa
    final recorte = tester.getRect(
      find
          .ancestor(of: find.text('detalle'), matching: find.byType(ClipRRect))
          .first,
    );
    expect(recorte.width, lessThan(800));
    expect(recorte.left, greaterThan(0));

    await tester.pumpAndSettle();
    expect(find.text('detalle'), findsOneWidget);

    Navigator.of(tester.element(find.text('detalle'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('tarjeta'), findsOneWidget);
  });
}
