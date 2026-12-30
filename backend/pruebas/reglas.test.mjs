/**
 * Pruebas de firestore.rules.
 *
 * Cubren sobre todo los dos huecos que traia la version documentada:
 *  1. los reportes ciudadanos quedaban publicos por un comodin de lectura
 *  2. un vecino podia ascenderse a admin editando su propio perfil
 *
 * Correr con:  npm run probar:reglas
 */
import {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} from '@firebase/rules-unit-testing';
import { doc, getDoc, setDoc, updateDoc, deleteDoc, serverTimestamp, Timestamp, writeBatch, deleteField } from 'firebase/firestore';
import { readFileSync } from 'fs';
import assert from 'node:assert';

const MID = 'teocaltiche';
const OTRO = 'villa-hidalgo';

const entorno = await initializeTestEnvironment({
  projectId: 'demo-miteocal',
  firestore: {
    rules: readFileSync('firestore.rules', 'utf8'),
    host: '127.0.0.1',
    port: 8080,
  },
});

const vecino = entorno.authenticatedContext('vecino1', { municipioId: MID, rol: 'vecino' });
const otroVecino = entorno.authenticatedContext('vecino2', { municipioId: MID, rol: 'vecino' });
const funcionario = entorno.authenticatedContext('func1', { municipioId: MID, rol: 'funcionario' });
const funcionarioAjeno = entorno.authenticatedContext('func2', { municipioId: OTRO, rol: 'funcionario' });
const anonimo = entorno.unauthenticatedContext();
const admin = entorno.authenticatedContext('admin1', { municipioId: MID, rol: 'admin' });

// Sembrar sin pasar por las reglas.
await entorno.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, `municipios/${MID}`), { nombre: 'Teocaltiche' });
  await setDoc(doc(db, `municipios/${MID}/reportes/R-1`), {
    uid: 'vecino1', tipo: 'bache', estado: 'recibido',
  });
  await setDoc(doc(db, `municipios/${MID}/noticias/N-1`), { titulo: 'Aviso' });
  await setDoc(doc(db, 'usuarios/vecino1'), {
    nombre: 'Vecino', municipioId: MID, rol: 'vecino',
  });
  // Panel
  await setDoc(doc(db, `municipios/${MID}/publicaciones/P-1`), {
    tipo: 'agua', canal: 'publico', autorUid: 'func1', publicarEn: Timestamp.fromMillis(Date.now() - 60000),
  });
  await setDoc(doc(db, `municipios/${MID}/publicaciones/P-PROG`), {
    tipo: 'corte', canal: 'publico', autorUid: 'func1', publicarEn: Timestamp.fromMillis(Date.now() + 86400000),
  });
  await setDoc(doc(db, `municipios/${MID}/certamenes/reina`), { certamen: 'reina', votacionAbierta: true });
  await setDoc(doc(db, `municipios/${MID}/certamenes/miss_chiquitita`), { certamen: 'miss_chiquitita', votacionAbierta: false });
  await setDoc(doc(db, `municipios/${MID}/pagos/PG-1`), {
    uid: 'vecino1', concepto: 'boleto', estado: 'pagado', usado: false, monto: 450, canal: 'app',
  });
  await setDoc(doc(db, `municipios/${MID}/solicitudes/S-1`), { uid: 'vecino1', estado: 'falta_documento', documentos: [{ nombre: 'INE', url: 'u1', estado: 'rechazado', motivo: 'Borrosa' }, { nombre: 'Acta', url: 'u2', estado: 'aceptado' }] });
  await setDoc(doc(db, `municipios/${MID}/calificaciones/C-1`), { uid: 'vecino1', estrellas: 4, vecinoNombre: 'Vecino' });
  await setDoc(doc(db, `municipios/${MID}/comercios/tacos-chuy`), { nombre: 'Tacos Chuy', metricas: { '2026-10': { ventas: 1000 } } });
  await setDoc(doc(db, `municipios/${MID}/escuelas/cbtis-247`), { nombre: 'CBTIS 247', activa: true, seguidores: 10 });
});

const pruebas = [];
const uidDe = new Map([[vecino, 'vecino1'], [otroVecino, 'vecino2']]);
const probar = (nombre, fn) => pruebas.push([nombre, fn]);

// Como la app: el reporte y la marca de limites/{uid} en un solo lote
const reportar = (ctx, ruta, datos) => {
  const db = ctx.firestore();
  const lote = writeBatch(db);
  const mid = ruta.split('/')[1];
  lote.set(doc(db, ruta), datos);
  lote.set(doc(db, `municipios/${mid}/limites/${uidDe.get(ctx)}`), { ultimo: serverTimestamp() });
  return lote.commit();
};

// ─── Lo publico es publico ───────────────────────────────────────────────
probar('cualquiera lee la identidad del municipio sin sesion', () =>
  assertSucceeds(getDoc(doc(anonimo.firestore(), `municipios/${MID}`))));

probar('cualquiera lee las noticias', () =>
  assertSucceeds(getDoc(doc(anonimo.firestore(), `municipios/${MID}/noticias/N-1`))));

// ─── Hueco 1: los reportes NO son publicos ───────────────────────────────
probar('un anonimo NO lee un reporte ciudadano', () =>
  assertFails(getDoc(doc(anonimo.firestore(), `municipios/${MID}/reportes/R-1`))));

probar('otro vecino NO lee el reporte ajeno', () =>
  assertFails(getDoc(doc(otroVecino.firestore(), `municipios/${MID}/reportes/R-1`))));

probar('el autor si lee su propio reporte', () =>
  assertSucceeds(getDoc(doc(vecino.firestore(), `municipios/${MID}/reportes/R-1`))));

probar('el funcionario del municipio si lo lee', () =>
  assertSucceeds(getDoc(doc(funcionario.firestore(), `municipios/${MID}/reportes/R-1`))));

// ─── Separacion entre municipios ─────────────────────────────────────────
probar('un funcionario de OTRO municipio NO lee el reporte', () =>
  assertFails(getDoc(doc(funcionarioAjeno.firestore(), `municipios/${MID}/reportes/R-1`))));

probar('un funcionario de OTRO municipio NO publica noticias aqui', () =>
  assertFails(setDoc(doc(funcionarioAjeno.firestore(), `municipios/${MID}/noticias/N-2`), { titulo: 'x' })));

probar('el funcionario propio si publica noticias', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `municipios/${MID}/noticias/N-2`), { titulo: 'ok' })));

// ─── Reportes: reglas de escritura ───────────────────────────────────────
probar('un vecino crea su reporte', () =>
  assertSucceeds(reportar(vecino, `municipios/${MID}/reportes/R-2`, {
    uid: 'vecino1', tipo: 'fuga', estado: 'recibido',
  })));

probar('un vecino NO crea un reporte a nombre de otro', () =>
  assertFails(reportar(vecino, `municipios/${MID}/reportes/R-3`, {
    uid: 'vecino2', tipo: 'fuga', estado: 'recibido',
  })));

const vecinoAnonimo = entorno.authenticatedContext('anon1', {});
const vecinoAjeno = entorno.authenticatedContext('vecino9', { municipioId: OTRO, rol: 'vecino' });
uidDe.set(vecinoAnonimo, 'anon1').set(vecinoAjeno, 'vecino9');

probar('un vecino con sesion anonima (sin claim) crea su reporte', () =>
  assertSucceeds(reportar(vecinoAnonimo, `municipios/${MID}/reportes/R-4`, {
    uid: 'anon1', tipo: 'bache', estado: 'recibido', descripcion: 'Hoyo grande', historial: [],
  })));

probar('el vecino anonimo lee su propio reporte', () =>
  assertSucceeds(getDoc(doc(vecinoAnonimo.firestore(), `municipios/${MID}/reportes/R-4`))));

probar('el vecino anonimo NO lee el reporte de otro', () =>
  assertFails(getDoc(doc(vecinoAnonimo.firestore(), `municipios/${MID}/reportes/R-1`))));

probar('un vecino de OTRO municipio NO reporta aqui', () =>
  assertFails(reportar(vecinoAjeno, `municipios/${MID}/reportes/R-5`, {
    uid: 'vecino9', tipo: 'bache', estado: 'recibido',
  })));

probar('NO se reporta en un municipio que no existe', () =>
  assertFails(reportar(vecinoAnonimo, 'municipios/no-existe/reportes/R-6', {
    uid: 'anon1', tipo: 'bache', estado: 'recibido',
  })));

probar('un reporte NO nace ya resuelto', () =>
  assertFails(reportar(vecinoAnonimo, `municipios/${MID}/reportes/R-7`, {
    uid: 'anon1', tipo: 'bache', estado: 'resuelto',
  })));

probar('un reporte NO trae campos extra (p. ej. respuesta del municipio)', () =>
  assertFails(reportar(vecinoAnonimo, `municipios/${MID}/reportes/R-8`, {
    uid: 'anon1', tipo: 'bache', estado: 'recibido', respuesta: 'ya quedo',
  })));

probar('un reporte NO usa un tipo inventado', () =>
  assertFails(reportar(vecinoAnonimo, `municipios/${MID}/reportes/R-9`, {
    uid: 'anon1', tipo: 'ovni', estado: 'recibido',
  })));

// ─── Límite: un reporte por minuto ───────────────────────────────────────
const vecinoPrisa = entorno.authenticatedContext('prisa1', {});
const vecinoVolvio = entorno.authenticatedContext('volvio1', {});
uidDe.set(vecinoPrisa, 'prisa1').set(vecinoVolvio, 'volvio1');
const rep = (uid) => ({ uid, tipo: 'bache', estado: 'recibido' });

probar('el primer reporte pasa y el segundo inmediato NO', async () => {
  await assertSucceeds(reportar(vecinoPrisa, `municipios/${MID}/reportes/L-1`, rep('prisa1')));
  await assertFails(reportar(vecinoPrisa, `municipios/${MID}/reportes/L-2`, rep('prisa1')));
});

probar('un reporte suelto, sin marcar su límite, NO pasa', () =>
  assertFails(setDoc(doc(vecinoPrisa.firestore(), `municipios/${MID}/reportes/L-3`), rep('prisa1'))));

probar('pasado el minuto vuelve a reportar', async () => {
  await entorno.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), `municipios/${MID}/limites/volvio1`),
    { ultimo: Timestamp.fromMillis(Date.now() - 5 * 60000) }));
  await assertSucceeds(reportar(vecinoVolvio, `municipios/${MID}/reportes/L-4`, rep('volvio1')));
});

probar('NO se reinicia el límite con una hora inventada', () =>
  assertFails(setDoc(doc(vecinoPrisa.firestore(), `municipios/${MID}/limites/prisa1`),
    { ultimo: Timestamp.fromMillis(Date.now() - 10 * 60000) })));

probar('NO se toca el límite de otro', () =>
  assertFails(setDoc(doc(vecinoPrisa.firestore(), `municipios/${MID}/limites/volvio1`), { ultimo: serverTimestamp() })));

const sinDatos = { nombre: 'Cuenta eliminada', telefono: '', direccion: '' };
const R4 = `municipios/${MID}/reportes/R-4`;

probar('el vecino quita sus datos de su reporte al eliminar la cuenta', () =>
  assertSucceeds(updateDoc(doc(vecinoAnonimo.firestore(), R4), sinDatos)));

probar('el vecino NO cambia su nombre por otro en un reporte enviado', () =>
  assertFails(updateDoc(doc(vecinoAnonimo.firestore(), R4), { ...sinDatos, nombre: 'Otra persona' })));

probar('el vecino NO aprovecha para cambiar el estado', () =>
  assertFails(updateDoc(doc(vecinoAnonimo.firestore(), R4), { ...sinDatos, estado: 'resuelto' })));

probar('el vecino NO quita los datos del reporte de otro', () =>
  assertFails(updateDoc(doc(vecinoAnonimo.firestore(), `municipios/${MID}/reportes/R-1`), sinDatos)));

probar('nadie borra un reporte, ni el funcionario', () =>
  assertFails(deleteDoc(doc(funcionario.firestore(), `municipios/${MID}/reportes/R-1`))));

// ─── El número verificado se lleva los reportes anónimos ─────────────────
const anonPrevio = entorno.authenticatedContext('anonP', {});
const cuentaTel = entorno.authenticatedContext('cuentaTel', { phone_number: '+523460000001' });
const otraCuentaTel = entorno.authenticatedContext('otraTel', { phone_number: '+523460000002' });
await entorno.withSecurityRulesDisabled(async (ctx) => {
  const db = ctx.firestore();
  await setDoc(doc(db, `municipios/${MID}/reportes/T-1`), {
    uid: 'anonP', tipo: 'bache', estado: 'recibido', nombre: 'Ana', telefono: '346', direccion: 'Calle 1',
    foto: 'https://x/f.jpg', geo: 'punto',
  });
  await setDoc(doc(db, `municipios/${MID}/reportes/T-2`), {
    uid: 'anonP', tipo: 'fuga', estado: 'resuelto', nombre: 'Ana', telefono: '346', direccion: 'Calle 1',
    foto: 'https://x/g.jpg', geo: 'punto', telefonoVerificado: '+523460000001',
  });
});
const T1 = `municipios/${MID}/reportes/T-1`;
const T2 = `municipios/${MID}/reportes/T-2`;

probar('la sesión anónima anota su número verificado en su reporte', () =>
  assertSucceeds(updateDoc(doc(anonPrevio.firestore(), T1), { telefonoVerificado: '+523460000001' })));
probar('NO anota algo que no es un teléfono', () =>
  assertFails(updateDoc(doc(anonPrevio.firestore(), T1), { telefonoVerificado: 'cualquiera' })));
probar('NO aprovecha para cambiar otra cosa', () =>
  assertFails(updateDoc(doc(anonPrevio.firestore(), T1), { telefonoVerificado: '+523460000001', estado: 'resuelto' })));
probar('la cuenta del número lee el reporte que mandó anónimo', () =>
  assertSucceeds(getDoc(doc(cuentaTel.firestore(), T1))));
probar('otra cuenta con otro número NO lo lee', () =>
  assertFails(getDoc(doc(otraCuentaTel.firestore(), T1))));
probar('la cuenta del número NO cambia el teléfono anotado', () =>
  assertFails(updateDoc(doc(cuentaTel.firestore(), T1), { telefonoVerificado: '+523460000002' })));

const borrar = { nombre: 'Cuenta eliminada', telefono: '', direccion: '' };
probar('al eliminar la cuenta NO quita la foto de un reporte abierto (evidencia)', () =>
  assertFails(updateDoc(doc(cuentaTel.firestore(), T1), { ...borrar, telefonoVerificado: deleteField(), foto: deleteField() })));
probar('al eliminar la cuenta quita datos y teléfono de un reporte abierto', () =>
  assertSucceeds(updateDoc(doc(cuentaTel.firestore(), T1), { ...borrar, telefonoVerificado: deleteField() })));
probar('de un reporte resuelto también quita foto y ubicación', () =>
  assertSucceeds(updateDoc(doc(cuentaTel.firestore(), T2), { ...borrar, telefonoVerificado: deleteField(), foto: deleteField(), geo: deleteField() })));
probar('NO cambia la foto por otra', async () => {
  await entorno.withSecurityRulesDisabled((ctx) => setDoc(doc(ctx.firestore(), `municipios/${MID}/reportes/T-3`), {
    uid: 'anonP', tipo: 'fuga', estado: 'resuelto', nombre: 'Ana', telefono: '346', direccion: '', foto: 'a' }));
  await assertFails(updateDoc(doc(anonPrevio.firestore(), `municipios/${MID}/reportes/T-3`), { ...borrar, foto: 'b' }));
});

// ─── Hueco 2: nadie se asciende solo ─────────────────────────────────────
probar('un vecino NO se pone rol de admin', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { rol: 'admin' })));

probar('un vecino NO se cambia de municipio', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { municipioId: OTRO })));

probar('un vecino si edita su nombre', () =>
  assertSucceeds(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { nombre: 'Nuevo' })));

probar('un campo nuevo no listado queda cerrado por omision', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { esSuperUsuario: true })));

probar('un vecino registra su telefono para notificaciones', () =>
  assertSucceeds(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), {
    fcmTokens: ['tok-1'], tipo: 'paisano', municipioElegido: MID, colonia: 'Centro',
  })));

probar('un vecino guarda lo que silencio', () =>
  assertSucceeds(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { silenciados: ['agua', 'reportes'] })));

probar('silenciados tiene que ser una lista', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { silenciados: 'agua' })));

probar('un vecino marca su cuenta como eliminada', () =>
  assertSucceeds(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { eliminada: true })));

probar('quien vuelve a registrarse reactiva su cuenta', () =>
  assertSucceeds(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { eliminada: false })));

probar('eliminada solo es si o no', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { eliminada: 'si' })));

probar('el tipo del vecino solo es local o paisano', () =>
  assertFails(updateDoc(doc(vecino.firestore(), 'usuarios/vecino1'), { tipo: 'admin' })));

probar('un vecino anonimo crea su perfil de notificaciones', () =>
  assertSucceeds(setDoc(doc(vecinoAnonimo.firestore(), `usuarios/anon1`), {
    nombre: 'Ana', telefono: '3460000000', colonia: 'Centro', tipo: 'local',
    municipioElegido: MID, fcmTokens: ['tok-2'],
  })));

probar('un vecino NO lee el perfil de otro', () =>
  assertFails(getDoc(doc(vecino.firestore(), 'usuarios/vecino2'))));

// ═══ Colecciones del panel ════════════════════════════════════════════════

// ─── Historial inmutable ─────────────────────────────────────────────────
probar('el funcionario publica a su nombre', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `municipios/${MID}/publicaciones/P-2`), {
    tipo: 'noticia', canal: 'publico', autorUid: 'func1', publicarEn: Timestamp.now(),
  })));

probar('el funcionario NO publica a nombre de otro', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `municipios/${MID}/publicaciones/P-3`), {
    tipo: 'noticia', canal: 'publico', autorUid: 'otro', publicarEn: Timestamp.now(),
  })));

probar('nadie edita una publicacion ya hecha', () =>
  assertFails(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/publicaciones/P-1`), { titulo: 'cambiado' })));

probar('cualquiera lee una publicacion publica que ya salio', () =>
  assertSucceeds(getDoc(doc(anonimo.firestore(), `municipios/${MID}/publicaciones/P-1`))));

probar('una publicacion programada NO se ve antes de tiempo', () =>
  assertFails(getDoc(doc(anonimo.firestore(), `municipios/${MID}/publicaciones/P-PROG`))));

probar('la bitacora no se puede borrar', () =>
  assertFails(deleteDoc(doc(funcionario.firestore(), `municipios/${MID}/auditoria/A-1`))));

probar('un vecino NO encola notificaciones', () =>
  assertFails(setDoc(doc(vecino.firestore(), `municipios/${MID}/notificaciones/N-1`), { estado: 'pendiente' })));

probar('el funcionario encola una notificacion pendiente', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `municipios/${MID}/notificaciones/N-2`), { estado: 'pendiente', titulo: 'x' })));

probar('el funcionario NO marca una notificacion como enviada', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `municipios/${MID}/notificaciones/N-3`), { estado: 'enviada' })));

// ─── Votos: uno por vecino y certamen ────────────────────────────────────
// Como en la app: sesión anónima que luego verificó su número por SMS
const votante = entorno.authenticatedContext('tel1', { phone_number: '+523461234567' });
const sinTelefono = entorno.authenticatedContext('anon7', {});
const votoReina = (uid, certamen, candidataId) => ({ uid, certamen, candidataId, colonia: 'centro', creadoEn: serverTimestamp() });

probar('un vecino con número verificado vota con id <certamen>_<uid>', () =>
  assertSucceeds(setDoc(doc(votante.firestore(), `municipios/${MID}/votos/reina_tel1`), votoReina('tel1', 'reina', 'k1'))));

probar('sin número verificado NO vota (sesiones anónimas sin límite)', () =>
  assertFails(setDoc(doc(sinTelefono.firestore(), `municipios/${MID}/votos/reina_anon7`), votoReina('anon7', 'reina', 'k1'))));

probar('un vecino NO vota con otro id (segundo voto)', () =>
  assertFails(setDoc(doc(votante.firestore(), `municipios/${MID}/votos/reina_tel1_bis`), votoReina('tel1', 'reina', 'k2'))));

probar('el vecino cambia su voto mientras la votación sigue abierta', () =>
  assertSucceeds(updateDoc(doc(votante.firestore(), `municipios/${MID}/votos/reina_tel1`), { candidataId: 'k2', creadoEn: serverTimestamp() })));

probar('al cambiar su voto NO lo pasa a otro certamen', () =>
  assertFails(updateDoc(doc(votante.firestore(), `municipios/${MID}/votos/reina_tel1`), { certamen: 'miss_chiquitita', creadoEn: serverTimestamp() })));

probar('otro vecino NO cambia el voto ajeno', () =>
  assertFails(updateDoc(doc(otroVecino.firestore(), `municipios/${MID}/votos/reina_tel1`), { candidataId: 'k3', creadoEn: serverTimestamp() })));

probar('el vecino lee su voto', () =>
  assertSucceeds(getDoc(doc(votante.firestore(), `municipios/${MID}/votos/reina_tel1`))));

probar('nadie vota con la votacion cerrada', () =>
  assertFails(setDoc(doc(votante.firestore(), `municipios/${MID}/votos/miss_chiquitita_tel1`), votoReina('tel1', 'miss_chiquitita', 'k5'))));

// ─── Sin claim municipioId (vecino con sesión anónima) ───────────────────
const anonSinClaim = entorno.authenticatedContext('anon8', {});
probar('un vecino sin claim califica la app', () =>
  assertSucceeds(setDoc(doc(anonSinClaim.firestore(), `municipios/${MID}/calificaciones/C-9`), { uid: 'anon8', estrellas: 5 })));
probar('un vecino sin claim lee su calificación', () =>
  assertSucceeds(getDoc(doc(anonSinClaim.firestore(), `municipios/${MID}/calificaciones/C-9`))));
probar('un vecino sin claim se registra como paisano', () =>
  assertSucceeds(setDoc(doc(anonSinClaim.firestore(), `municipios/${MID}/registrosPaisanos/RP-9`), { uid: 'anon8' })));
// ─── Trámites desde la app ───────────────────────────────────────────────
await entorno.withSecurityRulesDisabled((ctx) =>
  setDoc(doc(ctx.firestore(), `municipios/${MID}/tramites/TR-1`), { nombre: 'Constancia', dependencia: 'DIF', activo: true, costo: 120 }));
const manana = Timestamp.fromMillis(Date.now() + 86400000);
const solicitud = (uid, extra = {}) => ({
  folio: 'TRM-ABC234', tramiteId: 'TR-1', tramite: 'Constancia', dependencia: 'DIF', uid,
  vecinoNombre: 'Ana', telefono: '346', canal: 'app', documentos: [{ nombre: 'INE', url: null, estado: 'pendiente' }],
  estado: 'recibida', pago: { monto: 120, metodo: 'Ventanilla', estado: 'pendiente' }, cita: null,
  entrega: 'oficina', notas: [], creadoEn: serverTimestamp(), actualizadoEn: serverTimestamp(), ...extra,
});
// Como la app: limite + solicitud (+ apartado de cita) en un lote
const solicitar = (ctx, uid, id, datos, cita) => {
  const db = ctx.firestore();
  const lote = writeBatch(db);
  lote.set(doc(db, `municipios/${MID}/limites/${uid}_tramites`), { ultimo: serverTimestamp() });
  lote.set(doc(db, `municipios/${MID}/solicitudes/${id}`), datos);
  if (cita) lote.set(doc(db, `municipios/${MID}/citas/${cita}`), { dependencia: 'DIF', inicio: manana, uid, solicitudId: id, creadoEn: serverTimestamp() });
  return lote.commit();
};
const tramitador = entorno.authenticatedContext('tram1', {});
const tramitador2 = entorno.authenticatedContext('tram2', {});
const tramitador3 = entorno.authenticatedContext('tram3', {});

probar('un vecino sin claim inicia un trámite', () =>
  assertSucceeds(solicitar(anonSinClaim, 'anon8', 'S-9', solicitud('anon8'))));
probar('NO inicia otro trámite en el mismo minuto', () =>
  assertFails(solicitar(anonSinClaim, 'anon8', 'S-11', solicitud('anon8'))));
probar('un vecino de OTRO municipio NO inicia trámites aquí', () =>
  assertFails(solicitar(vecinoAjeno, 'vecino9', 'S-10', solicitud('vecino9'))));
probar('NO se marca el trámite como pagado', () =>
  assertFails(solicitar(tramitador, 'tram1', 'S-12', solicitud('tram1', { pago: { monto: 120, metodo: 'x', estado: 'pagado' } }))));
probar('NO pide un trámite que no existe', () =>
  assertFails(solicitar(tramitador, 'tram1', 'S-13', solicitud('tram1', { tramiteId: 'NO-EXISTE' }))));
probar('NO nace con notas del personal ni ya revisada', async () => {
  await assertFails(solicitar(tramitador, 'tram1', 'S-14', solicitud('tram1', { notas: [{ texto: 'ok' }] })));
  await assertFails(solicitar(tramitador, 'tram1', 'S-15', solicitud('tram1', { estado: 'lista' })));
});
probar('NO pone su propio monto a pagar', async () => {
  await assertFails(solicitar(tramitador3, 'tram3', 'S-30', solicitud('tram3', { pago: { monto: 0, metodo: 'Ventanilla', estado: 'pendiente' } })));
  await assertFails(solicitar(tramitador3, 'tram3', 'S-31', solicitud('tram3', { pago: null })));
});
probar('NO cambia la dependencia ni el nombre del trámite', async () => {
  await assertFails(solicitar(tramitador3, 'tram3', 'S-32', solicitud('tram3', { dependencia: 'Registro Civil' })));
  await assertFails(solicitar(tramitador3, 'tram3', 'S-33', solicitud('tram3', { tramite: 'Otro' })));
});
probar('NO manda documentos ya aceptados', () =>
  assertFails(solicitar(tramitador3, 'tram3', 'S-34', solicitud('tram3', { documentos: [{ nombre: 'INE', url: null, estado: 'aceptado' }] }))));
probar('NO aparta un turno de otra oficina', () => {
  const db = tramitador3.firestore();
  const lote = writeBatch(db);
  lote.set(doc(db, `municipios/${MID}/limites/tram3_tramites`), { ultimo: serverTimestamp() });
  lote.set(doc(db, `municipios/${MID}/solicitudes/S-35`), solicitud('tram3', { cita: manana, citaId: 'rc_1_1' }));
  lote.set(doc(db, `municipios/${MID}/citas/rc_1_1`), { dependencia: 'Registro Civil', inicio: manana, uid: 'tram3', solicitudId: 'S-35', creadoEn: serverTimestamp() });
  return assertFails(lote.commit());
});
probar('aparta su cita junto con la solicitud', () =>
  assertSucceeds(solicitar(tramitador, 'tram1', 'S-16', solicitud('tram1', { cita: manana, citaId: 'dif_1_1' }), 'dif_1_1')));
probar('otro vecino NO se queda con el mismo turno', () =>
  assertFails(solicitar(tramitador2, 'tram2', 'S-17', solicitud('tram2', { cita: manana, citaId: 'dif_1_1' }), 'dif_1_1')));
probar('sí toma la otra ventanilla de ese turno', () =>
  assertSucceeds(solicitar(tramitador2, 'tram2', 'S-18', solicitud('tram2', { cita: manana, citaId: 'dif_1_2' }), 'dif_1_2')));
probar('NO aparta turnos sin solicitud', () =>
  assertFails(setDoc(doc(tramitador3.firestore(), `municipios/${MID}/citas/dif_2_1`),
    { dependencia: 'DIF', inicio: manana, uid: 'tram3', solicitudId: 'S-99', creadoEn: serverTimestamp() })));
probar('NO dice tener cita sin apartarla', () =>
  assertFails(solicitar(tramitador3, 'tram3', 'S-19', solicitud('tram3', { cita: manana, citaId: 'dif_3_1' }))));
probar('el vecino ve qué turnos están apartados', () =>
  assertSucceeds(getDoc(doc(tramitador3.firestore(), `municipios/${MID}/citas/dif_1_1`))));
probar('el vecino NO libera el turno de otro', () =>
  assertFails(deleteDoc(doc(tramitador3.firestore(), `municipios/${MID}/citas/dif_1_1`))));
probar('al eliminar su cuenta vacía nombre y teléfono del trámite', () =>
  assertSucceeds(updateDoc(doc(tramitador.firestore(), `municipios/${MID}/solicitudes/S-16`), { vecinoNombre: 'Cuenta eliminada', telefono: '' })));
probar('NO cambia su nombre por otro en el trámite', () =>
  assertFails(updateDoc(doc(tramitador2.firestore(), `municipios/${MID}/solicitudes/S-18`), { vecinoNombre: 'Otra' })));

// ─── Pagos ───────────────────────────────────────────────────────────────
probar('el vecino lee su pago', () =>
  assertSucceeds(getDoc(doc(vecino.firestore(), `municipios/${MID}/pagos/PG-1`))));

probar('otro vecino NO lee ese pago', () =>
  assertFails(getDoc(doc(otroVecino.firestore(), `municipios/${MID}/pagos/PG-1`))));

probar('un vecino NO se crea un pago (lo hara la pasarela)', () =>
  assertFails(setDoc(doc(vecino.firestore(), `municipios/${MID}/pagos/PG-2`), { uid: 'vecino1', canal: 'app', estado: 'pagado' })));

probar('el funcionario registra venta de taquilla', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/PG-3`), { uid: null, canal: 'taquilla', estado: 'pagado' })));

probar('el funcionario valida el boleto en la entrada', () =>
  assertSucceeds(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/PG-1`), { usado: true })));

probar('el funcionario NO cambia el monto de un pago', () =>
  assertFails(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/PG-1`), { monto: 1 })));

// ─── Tramites ────────────────────────────────────────────────────────────
const S1 = `municipios/${MID}/solicitudes/S-1`;
const acta = { nombre: 'Acta', url: 'u2', estado: 'aceptado' };
const corregir = (documentos) => updateDoc(doc(vecino.firestore(), S1), { documentos, estado: 'recibida', actualizadoEn: serverTimestamp() });
probar('al corregir NO se marca un documento como aceptado', () =>
  assertFails(corregir([{ nombre: 'INE', url: 'n1', estado: 'aceptado' }, acta])));
probar('al corregir NO quita ni cambia los documentos ya aceptados', async () => {
  await assertFails(corregir([{ nombre: 'INE', url: 'n1', estado: 'pendiente' }]));
  await assertFails(corregir([{ nombre: 'INE', url: 'n1', estado: 'pendiente' }, { ...acta, url: 'otra' }]));
});
probar('al corregir NO cambia el nombre del documento', () =>
  assertFails(corregir([{ nombre: 'Pasaporte', url: 'n1', estado: 'pendiente' }, acta])));
probar('el vecino re-sube documentos cuando se los piden', () =>
  assertSucceeds(corregir([{ nombre: 'INE', url: 'n1', estado: 'pendiente' }, acta])));

probar('el vecino NO se marca su tramite como listo', () =>
  assertFails(updateDoc(doc(vecino.firestore(), `municipios/${MID}/solicitudes/S-1`), { estado: 'lista' })));

// ─── Calificaciones: datos personales, solo admin ────────────────────────
probar('el funcionario NO lee calificaciones (CRM)', () =>
  assertFails(getDoc(doc(funcionario.firestore(), `municipios/${MID}/calificaciones/C-1`))));

probar('el admin si lee calificaciones', () =>
  assertSucceeds(getDoc(doc(admin.firestore(), `municipios/${MID}/calificaciones/C-1`))));

probar('el admin responde sin tocar las estrellas', () =>
  assertSucceeds(updateDoc(doc(admin.firestore(), `municipios/${MID}/calificaciones/C-1`), { respuesta: 'Gracias' })));

probar('el admin NO cambia las estrellas', () =>
  assertFails(updateDoc(doc(admin.firestore(), `municipios/${MID}/calificaciones/C-1`), { estrellas: 5 })));

// ─── Escuelas: los seguidores los cuenta el servidor ─────────────────────
probar('cualquiera lee las escuelas', () =>
  assertSucceeds(getDoc(doc(anonimo.firestore(), `municipios/${MID}/escuelas/cbtis-247`))));

probar('el funcionario edita los datos de la escuela', () =>
  assertSucceeds(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/escuelas/cbtis-247`), { director: 'Mtra. Ruiz' })));

probar('el funcionario NO altera los seguidores', () =>
  assertFails(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/escuelas/cbtis-247`), { seguidores: 9999 })));

probar('el funcionario NO crea una escuela con seguidores inventados', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `municipios/${MID}/escuelas/nueva`), { nombre: 'Nueva', seguidores: 500 })));

// ─── Compras simuladas ───────────────────────────────────────────────────
probar('el funcionario registra una compra simulada marcada', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/SIM-1`), { canal: 'simulacion', simulado: true, estado: 'pendiente' })));

probar('una compra simulada sin marca se rechaza', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/SIM-2`), { canal: 'simulacion', estado: 'pagado' })));

probar('el funcionario NO crea un pago "en linea" haciendolo pasar por real', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `municipios/${MID}/pagos/SIM-3`), { canal: 'app', simulado: true, estado: 'pagado' })));

// ─── Comercios: las ventas las escribe el servidor ───────────────────────
probar('el funcionario edita los datos del comercio', () =>
  assertSucceeds(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/comercios/tacos-chuy`), { whatsapp: '+523460000000' })));

probar('el funcionario NO infla las ventas de un comercio', () =>
  assertFails(updateDoc(doc(funcionario.firestore(), `municipios/${MID}/comercios/tacos-chuy`), { metricas: { '2026-10': { ventas: 999999 } } })));

probar('nadie borra un comercio', () =>
  assertFails(deleteDoc(doc(funcionario.firestore(), `municipios/${MID}/comercios/tacos-chuy`))));

// ─── Propuestas: el vecino propone, el municipio publica ─────────────────
const PROP = `municipios/${MID}/propuestas`;
const vacante = (x = {}) => ({
  uid: 'anon1', tipo: 'vacante', titulo: 'Cajera', mensaje: 'Con experiencia', nombre: 'Ana', telefono: '3460000000',
  datos: { negocio: 'Abarrotes', categoria: 'Medio tiempo', contacto: '3460000000' },
  estado: 'pendiente', creadoEn: serverTimestamp(), ...x,
});
const sembrar = (ruta, datos) => entorno.withSecurityRulesDisabled((c) => setDoc(doc(c.firestore(), ruta), datos));
const enAnon = (ruta) => doc(vecinoAnonimo.firestore(), ruta);
const enFunc = (ruta) => doc(funcionario.firestore(), ruta);

probar('el vecino propone una vacante', () => assertSucceeds(setDoc(enAnon(`${PROP}/V1`), vacante())));
probar('sin sesion NO se propone', () => assertFails(setDoc(doc(anonimo.firestore(), `${PROP}/V2`), vacante())));
probar('NO propone a nombre de otro', () => assertFails(setDoc(enAnon(`${PROP}/V3`), vacante({ uid: 'vecino1' }))));
probar('NO se autoaprueba', () => assertFails(setDoc(enAnon(`${PROP}/V4`), vacante({ estado: 'publicada' }))));
probar('NO propone un tipo del municipio', () => assertFails(setDoc(enAnon(`${PROP}/V5`), vacante({ tipo: 'agua' }))));
probar('NO mete campos inventados', () => assertFails(setDoc(enAnon(`${PROP}/V6`), vacante({ datos: { destacado: 'si' } }))));
probar('NO manda textos enormes', () => assertFails(setDoc(enAnon(`${PROP}/V7`), vacante({ mensaje: 'x'.repeat(1501) }))));
probar('el autor ve su propuesta', () => assertSucceeds(getDoc(enAnon(`${PROP}/V1`))));
probar('otro vecino NO la ve', () => assertFails(getDoc(doc(otroVecino.firestore(), `${PROP}/V1`))));
probar('el funcionario de otro municipio NO la ve', () => assertFails(getDoc(doc(funcionarioAjeno.firestore(), `${PROP}/V1`))));
probar('el autor NO cambia su estado', () => assertFails(updateDoc(enAnon(`${PROP}/V1`), { estado: 'publicada' })));
probar('el funcionario NO cambia lo que escribio el vecino', () =>
  assertFails(updateDoc(enFunc(`${PROP}/V1`), { estado: 'publicada', titulo: 'Otra cosa' })));
probar('el funcionario la publica', () => assertSucceeds(updateDoc(enFunc(`${PROP}/V1`), { estado: 'publicada', publicacionId: 'PV1' })));
probar('una ya resuelta NO se vuelve a resolver', () => assertFails(updateDoc(enFunc(`${PROP}/V1`), { estado: 'rechazada' })));

const pubVecino = { tipo: 'vacante', canal: 'publico', autorUid: 'func1', propuestaId: 'V1', mensaje: 'Con experiencia',
  datos: { contacto: '3460000000' }, publicarEn: Timestamp.fromMillis(Date.now() - 60000), caducaEn: null };
const retirar = () => ({ caducaEn: serverTimestamp(), datos: {}, mensaje: '' });
probar('el autor NO reescribe su anuncio publicado', async () => {
  await sembrar(`municipios/${MID}/publicaciones/PV1`, pubVecino);
  await assertFails(updateDoc(enAnon(`municipios/${MID}/publicaciones/PV1`), { ...retirar(), mensaje: 'Otra cosa' }));
});
probar('otro vecino NO retira el anuncio', () =>
  assertFails(updateDoc(doc(otroVecino.firestore(), `municipios/${MID}/publicaciones/PV1`), retirar())));
probar('el autor NO retira un aviso del municipio', () =>
  assertFails(updateDoc(enAnon(`municipios/${MID}/publicaciones/P-1`), retirar())));
probar('el autor retira su anuncio', () => assertSucceeds(updateDoc(enAnon(`municipios/${MID}/publicaciones/PV1`), retirar())));

probar('el dueño oculta el negocio que propuso, sin destacarse solo', async () => {
  await sembrar(`${PROP}/N1`, { ...vacante({ tipo: 'comercio' }), creadoEn: Timestamp.now(), estado: 'publicada', publicacionId: 'fonda' });
  const ruta = `municipios/${MID}/comercios/fonda`;
  await sembrar(ruta, { nombre: 'Fonda', activo: true, whatsapp: '+523460000000', direccion: 'Centro', propuestaId: 'N1' });
  await assertFails(updateDoc(enAnon(ruta), { destacado: true }));
  await assertSucceeds(updateDoc(enAnon(ruta), { activo: false, whatsapp: '', direccion: '' }));
});
probar('otro vecino NO borra la propuesta', () => assertFails(deleteDoc(doc(otroVecino.firestore(), `${PROP}/V1`))));
probar('el autor borra su propuesta', () => assertSucceeds(deleteDoc(enAnon(`${PROP}/V1`))));

// ─── Encuestas ───────────────────────────────────────────────────────────
const ENC = `municipios/${MID}/encuestas`;
const voto = (opcion, extra = {}) => ({ opcion, creadoEn: serverTimestamp(), ...extra });
probar('el funcionario crea una encuesta', () =>
  assertSucceeds(setDoc(doc(funcionario.firestore(), `${ENC}/E1`), { pregunta: '¿Qué calle pavimentamos?', opciones: ['Hidalgo', 'Morelos'], activa: true, cierraEn: null })));
probar('un vecino NO crea encuestas', () =>
  assertFails(setDoc(doc(vecino.firestore(), `${ENC}/E9`), { pregunta: 'x', opciones: ['a', 'b'], activa: true })));
probar('una encuesta con una sola opción NO se guarda', () =>
  assertFails(setDoc(doc(funcionario.firestore(), `${ENC}/E8`), { pregunta: 'x', opciones: ['a'], activa: true })));
probar('cualquiera lee una encuesta activa', async () => {
  await sembrar(`${ENC}/E2`, { pregunta: 'Cerrada', opciones: ['a', 'b'], activa: false });
  await sembrar(`${ENC}/E3`, { pregunta: 'Vencida', opciones: ['a', 'b'], activa: true, cierraEn: Timestamp.fromMillis(Date.now() - 60000) });
  await assertSucceeds(getDoc(enAnon(`${ENC}/E1`)));
  await assertFails(getDoc(enAnon(`${ENC}/E2`)));
});
probar('un vecino anónimo vota', () => assertSucceeds(setDoc(enAnon(`${ENC}/E1/votos/anon1`), voto(1, { colonia: 'Centro' }))));
probar('NO vota dos veces', () => assertFails(setDoc(enAnon(`${ENC}/E1/votos/anon1`), voto(0))));
probar('NO vota a nombre de otro', () => assertFails(setDoc(enAnon(`${ENC}/E1/votos/vecino1`), voto(0))));
probar('NO vota una opción que no existe', () => assertFails(setDoc(doc(vecino.firestore(), `${ENC}/E1/votos/vecino1`), voto(5))));
probar('NO vota en una encuesta cerrada o vencida', async () => {
  await assertFails(setDoc(doc(vecino.firestore(), `${ENC}/E2/votos/vecino1`), voto(0)));
  await assertFails(setDoc(doc(vecino.firestore(), `${ENC}/E3/votos/vecino1`), voto(0)));
});
probar('el vecino ve su voto, no el de otros', async () => {
  await assertSucceeds(getDoc(enAnon(`${ENC}/E1/votos/anon1`)));
  await assertFails(getDoc(doc(vecino.firestore(), `${ENC}/E1/votos/anon1`)));
});
probar('el funcionario ve los votos', () => assertSucceeds(getDoc(doc(funcionario.firestore(), `${ENC}/E1/votos/anon1`))));

// ─── Veda electoral ──────────────────────────────────────────────────────
const VEDA = `municipios/${MID}/config/veda`;
const noticiaPub = (categoria) => ({ tipo: 'noticia', canal: 'publico', autorUid: 'func1', titulo: 'x', datos: { categoria } });
probar('un funcionario NO enciende la veda (solo el admin)', () =>
  assertFails(setDoc(doc(funcionario.firestore(), VEDA), { activa: true })));
probar('el admin enciende la veda', () =>
  assertSucceeds(setDoc(doc(admin.firestore(), VEDA), { activa: true, motivo: 'Campaña 2027', desde: '', hasta: '' })));
probar('en veda NO se publica una noticia de obras o gobierno', async () => {
  await assertFails(setDoc(enFunc(`municipios/${MID}/noticias/NV-1`), { titulo: 'Inauguramos', categoria: 'Obras' }));
  await assertFails(setDoc(enFunc(`municipios/${MID}/publicaciones/PV-1`), noticiaPub('Gobierno')));
});
probar('en veda sí se publica salud y protección civil', async () => {
  await assertSucceeds(setDoc(enFunc(`municipios/${MID}/noticias/NV-2`), { titulo: 'Vacunación', categoria: 'Salud' }));
  await assertSucceeds(setDoc(enFunc(`municipios/${MID}/publicaciones/PV-2`), noticiaPub('Seguridad')));
});
probar('en veda siguen los avisos de servicios (agua, cierres)', () =>
  assertSucceeds(setDoc(enFunc(`municipios/${MID}/publicaciones/PV-3`), { tipo: 'corte', canal: 'publico', autorUid: 'func1', titulo: 'Corte' })));
probar('en veda se puede retirar una noticia', () =>
  assertSucceeds(deleteDoc(enFunc(`municipios/${MID}/noticias/N-2`))));
probar('en veda NO se abre una encuesta ni se vota', async () => {
  await assertFails(setDoc(enFunc(`${ENC}/EV`), { pregunta: '¿Qué obra sigue?', opciones: ['a', 'b'], activa: true }));
  await assertFails(setDoc(doc(otroVecino.firestore(), `${ENC}/E1/votos/vecino2`), voto(0)));
});
probar('el admin apaga la veda y todo vuelve', async () => {
  await assertSucceeds(setDoc(doc(admin.firestore(), VEDA), { activa: false, motivo: '', desde: '', hasta: '' }));
  await assertSucceeds(setDoc(enFunc(`municipios/${MID}/noticias/NV-3`), { titulo: 'Obra', categoria: 'Obras' }));
});

// ─── «No tengo agua» ─────────────────────────────────────────────────────
const sinAgua1 = entorno.authenticatedContext('agua1', {});
const sinAgua2 = entorno.authenticatedContext('agua2', {});
const avisar = (ctx, uid, id, extra = {}) => {
  const db = ctx.firestore();
  const lote = writeBatch(db);
  lote.set(doc(db, `municipios/${MID}/limites/${uid}_agua`), { ultimo: serverTimestamp() });
  lote.set(doc(db, `municipios/${MID}/sinAgua/${id}`), { uid, colonia: 'teocaltiche-centro', creadoEn: serverTimestamp(), regresoEn: null, ...extra });
  return lote.commit();
};
probar('un vecino avisa que no tiene agua', () => assertSucceeds(avisar(sinAgua1, 'agua1', 'A-1')));
probar('NO vuelve a avisar en menos de 30 minutos', () => assertFails(avisar(sinAgua1, 'agua1', 'A-2')));
probar('NO avisa sin pasar por el límite', () =>
  assertFails(setDoc(doc(sinAgua2.firestore(), `municipios/${MID}/sinAgua/A-3`), { uid: 'agua2', colonia: 'x', creadoEn: serverTimestamp(), regresoEn: null })));
probar('NO avisa a nombre de otro ni con datos de más', async () => {
  await assertFails(avisar(sinAgua2, 'agua2', 'A-4', { uid: 'agua1' }));
  await assertFails(avisar(sinAgua2, 'agua2', 'A-5', { telefono: '346' }));
});
probar('otro vecino ve cuántos avisaron', () => assertSucceeds(getDoc(doc(sinAgua2.firestore(), `municipios/${MID}/sinAgua/A-1`))));
probar('alguien sin sesión NO ve los avisos', () => assertFails(getDoc(doc(anonimo.firestore(), `municipios/${MID}/sinAgua/A-1`))));
probar('otro vecino NO marca que ya regresó el agua', () =>
  assertFails(updateDoc(doc(sinAgua2.firestore(), `municipios/${MID}/sinAgua/A-1`), { regresoEn: serverTimestamp() })));
probar('el vecino marca que ya regresó, una sola vez', async () => {
  await assertSucceeds(updateDoc(doc(sinAgua1.firestore(), `municipios/${MID}/sinAgua/A-1`), { regresoEn: serverTimestamp() }));
  await assertFails(updateDoc(doc(sinAgua1.firestore(), `municipios/${MID}/sinAgua/A-1`), { regresoEn: serverTimestamp() }));
});
probar('nadie borra un aviso', () => assertFails(deleteDoc(doc(sinAgua1.firestore(), `municipios/${MID}/sinAgua/A-1`))));

// ─── Correr ──────────────────────────────────────────────────────────────
let ok = 0, fallo = 0;
for (const [nombre, fn] of pruebas) {
  try {
    await fn();
    console.log(`  ok   ${nombre}`);
    ok++;
  } catch (e) {
    console.log(`  FALLA ${nombre}\n        ${e.message?.split('\n')[0]}`);
    fallo++;
  }
}
await entorno.cleanup();
console.log(`\n${ok} pasaron, ${fallo} fallaron`);
assert.strictEqual(fallo, 0, 'hay reglas de seguridad que no se cumplen');
