import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miteocal/datos/repositorio_firestore.dart';
import 'package:miteocal/navegacion/concha_principal.dart';
import 'package:miteocal/navegacion/pestanas.dart';

import 'modulos_test.dart' show montar, tocar;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:miteocal/datos/modelos/perfil.dart';
import 'package:miteocal/datos/modelos/tramite.dart';
import 'package:miteocal/datos/repositorio_demo.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('los turnos salen en hora de Teocaltiche, no del teléfono', () {
    const a = Agenda(dependencia: 'DIF', inicio: '09:00', fin: '10:00', minutos: 20);
    // Lunes 4 de enero de 2027
    final t = a.turnos(DateTime.utc(2027, 1, 4));
    expect(t.length, 3);
    expect(t.first, DateTime.utc(2027, 1, 4, 15)); // 9:00 en UTC−6
    expect(relojMunicipio(t.last).hour, 9);
    expect(relojMunicipio(t.last).minute, 40);
  });

  test('sin turnos en fin de semana ni en días inhábiles', () {
    const a = Agenda(dependencia: 'DIF', inhabiles: ['2027-01-05']);
    expect(a.turnos(DateTime.utc(2027, 1, 3)), isEmpty); // domingo
    expect(a.turnos(DateTime.utc(2027, 1, 5)), isEmpty); // inhábil
    expect(a.turnos(DateTime.utc(2027, 1, 6)), isNotEmpty);
  });

  test('el apartado de cita se identifica por dependencia, hora y ventanilla', () {
    final t = DateTime.utc(2027, 1, 4, 15, 20);
    expect(idCita('Registro Civil', t, 2), 'registro-civil_202701040920_2');
    expect(idCita('Secretaría General', t, 1), 'secretaria-general_202701040920_1');
  });

  test('un turno con todas sus ventanillas tomadas ya no se ofrece', () async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    final tramite = RepositorioDemo.tramitesDeEjemplo.firstWhere((t) => t.conCita);
    final agenda = await repo.agendaDe(tramite.dependencia);
    final dia = DateTime.utc(2027, 1, 4);
    final turno = agenda.turnos(dia).first;
    const yo = Perfil(uid: 'u1', nombre: 'Ana', telefono: '3461234567', coloniaId: 'centro');
    for (var v = 0; v < agenda.ventanillas; v++) {
      await repo.enviarSolicitud(
        NuevaSolicitud(tramite: tramite, fotos: const [], cita: turno),
        yo,
      );
    }
    expect(await repo.turnosOcupados(agenda, dia), contains(turno));
    expect(
      () => repo.enviarSolicitud(
        NuevaSolicitud(tramite: tramite, fotos: const [], cita: turno),
        yo,
      ),
      throwsA(isA<CitaOcupada>()),
    );
  });

  test('la solicitud aparece en Mis trámites y se puede corregir', () async {
    final repo = RepositorioDemo(latencia: Duration.zero);
    final t = RepositorioDemo.tramitesDeEjemplo.first;
    const yo = Perfil(uid: 'u1', nombre: 'Ana', telefono: '3461234567', coloniaId: 'centro');
    final s = await repo.enviarSolicitud(
      NuevaSolicitud(tramite: t, fotos: [null, [1, 2, 3]]),
      yo,
    );
    expect(s.folio, startsWith('TRM-'));
    expect(s.documentos.first.url, isNull);
    expect(s.documentos[1].url, isNotNull);
    expect((await repo.misSolicitudes().first).single.id, s.id);
  });

  group('Firestore', () {
    late FakeFirebaseFirestore bd;
    late RepositorioFirestore repo;
    const yo = Perfil(uid: 'local', nombre: 'Ana', telefono: '3461234567', coloniaId: 'centro');

    setUp(() async {
      bd = FakeFirebaseFirestore();
      repo = RepositorioFirestore(bd: bd, uidDeSesion: () async => 'anon1');
      await bd.doc('municipios/teocaltiche/tramites/T1').set({
        'nombre': 'Constancia de residencia',
        'dependencia': 'Secretaría General',
        'requisitos': ['INE'],
        'costo': 120,
        'modalidad': 'mixta',
        'activo': true,
      });
      await bd.doc('municipios/teocaltiche/tramites/T2').set({
        'nombre': 'Viejo',
        'dependencia': 'DIF',
        'activo': false,
      });
    });

    test('solo lista los trámites activos', () async {
      final l = await repo.tramites();
      expect(l.map((t) => t.id), ['T1']);
    });

    test('la solicitud lleva la forma que lee el panel', () async {
      final t = (await repo.tramites()).single;
      final s = await repo.enviarSolicitud(NuevaSolicitud(tramite: t, fotos: const [null]), yo);
      final d = (await bd.doc('municipios/teocaltiche/solicitudes/${s.id}').get()).data()!;
      expect(d['uid'], 'anon1');
      expect(d['canal'], 'app');
      expect(d['estado'], 'recibida');
      expect(d['pago'], {'monto': 120, 'metodo': 'Ventanilla', 'estado': 'pendiente'});
      expect((d['documentos'] as List).single, {'nombre': 'INE', 'url': null, 'estado': 'pendiente'});
      expect((await bd.doc('municipios/teocaltiche/limites/anon1_tramites').get()).exists, isTrue);
    });

    test('con cita aparta el turno y no deja repetirlo', () async {
      final t = Tramite.desdeMapa('T3', {
        'nombre': 'Consulta', 'dependencia': 'DIF', 'modalidad': 'cita', 'activo': true,
      })!;
      await bd.doc('municipios/teocaltiche/tramites/T3').set({'activo': true, 'nombre': 'Consulta', 'dependencia': 'DIF'});
      final agenda = await repo.agendaDe('DIF');
      final dia = DateTime.utc(2030, 1, 7); // lunes
      final turno = agenda.turnos(dia).first;
      final s = await repo.enviarSolicitud(NuevaSolicitud(tramite: t, fotos: const [], cita: turno), yo);
      final d = (await bd.doc('municipios/teocaltiche/solicitudes/${s.id}').get()).data()!;
      final cita = (await bd.doc('municipios/teocaltiche/citas/${d['citaId']}').get()).data()!;
      expect(cita['solicitudId'], s.id);
      expect(await repo.turnosOcupados(agenda, dia), contains(turno));
    });
  });

  testWidgets('el vecino pide un trámite desde Servicios', (t) async {
    final (repo, _) = await montar(t, const ConchaPrincipal(), pestana: Pestanas.servicios);
    await tocar(t, find.text('Trámites'));
    await tocar(t, find.text('Constancia de residencia'));
    // El botón gira mientras el diálogo del folio está abierto: sin settle
    await t.ensureVisible(find.text('Enviar solicitud'));
    await t.tap(find.text('Enviar solicitud'));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('Folio TRM-'), findsOneWidget);
    await t.tap(find.text('Listo'));
    await t.pumpAndSettle();
    expect(find.text('MIS TRÁMITES'), findsOneWidget);
    expect(repo.solicitudes.single.tramite, 'Constancia de residencia');
  });
}
