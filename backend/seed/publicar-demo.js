#!/usr/bin/env node
/**
 * Publica el "día de demo" de Teocaltiche para el video y la presentación:
 * estado del agua de hoy (con presión, calidad y bitácora), un corte
 * programado, cierres viales, avisos escolares y uno de basura. Escribe igual
 * que el panel (publicaciones + agua/{hoy} + obras + auditoría), así se ve lo
 * mismo en el panel y en la app.
 *
 *   GOOGLE_APPLICATION_CREDENTIALS=~/llaves/miteocal-admin.json \
 *     node seed/publicar-demo.js --produccion
 *
 * Para que llegue una NOTIFICACIÓN al teléfono (con la app abierta), publica
 * un aviso nuevo en ese momento:
 *   ... node seed/publicar-demo.js --produccion --aviso
 *
 * Notificación de AGUA ("El agua vuelve ~15:30") o de que ya regresó:
 *   ... node seed/publicar-demo.js --produccion --agua
 *   ... node seed/publicar-demo.js --produccion --agua-volvio
 *
 * Por defecto la falla es del pozo Los Órganos (Los Ángeles, CTM, Lomas);
 * otro pozo: --pozo "El Salitre".
 *
 * Es idempotente: ids fijos, correrlo dos veces no duplica.
 */
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');

const MUNICIPIO = 'teocaltiche';
const aProduccion = process.argv.includes('--produccion');
const soloAviso = process.argv.includes('--aviso');
const aguaNueva = process.argv.includes('--agua');
const aguaVolvio = process.argv.includes('--agua-volvio');
if (!aProduccion && !process.env.FIRESTORE_EMULATOR_HOST) {
  process.env.FIRESTORE_EMULATOR_HOST = 'localhost:8080';
}
initializeApp({ projectId: process.env.FIREBASE_PROJECT_ID || 'miteocal' });
const db = getFirestore();
const raiz = db.collection('municipios').doc(MUNICIPIO);

const ahora = new Date();
const hace = (min) => Timestamp.fromDate(new Date(ahora.getTime() - min * 60_000));
const en = (dias, h = 23, m = 59) => {
  const d = new Date(ahora); d.setDate(d.getDate() + dias); d.setHours(h, m, 0, 0);
  return Timestamp.fromDate(d);
};
const dia = (d) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
const masDias = (n) => { const d = new Date(ahora); d.setDate(d.getDate() + n); return d; };
const hoy = dia(ahora);
const COLONIA = 'Teocaltiche Centro';
// La falla de la demo es del pozo que abastece Los Ángeles (--pozo para otro)
const iPozo = process.argv.indexOf('--pozo');
const POZO = iPozo > 0 ? process.argv[iPozo + 1] : 'Los Órganos';
const reales = require('./teocaltiche-reales.json');
const DEL_POZO = reales.colonias.filter((c) => c.pozo === POZO).map((c) => c.nombre);
const COLONIA_POZO = DEL_POZO.includes('Los Ángeles') ? 'Los Ángeles' : DEL_POZO[0];
/** Mismo estado para cada colonia que abastece el pozo (lo que lee el panel) */
const porColonia = (estado) => Object.fromEntries(DEL_POZO.map((n) => [n, estado]));
const AUTOR = { autorNombre: 'Laura G. · Agua Potable', autorUid: 'demo' };

/** Una publicación con la forma que escribe el panel (lib/datos.ts → publicar) */
const pub = (x) => ({
  canal: 'publico', colonia: null, estado: null, horaEstimada: null, notificar: false, alcance: null,
  municipioId: MUNICIPIO, datos: {}, ...AUTOR, creadoEn: x.publicarEn, ...x,
});

async function avisoNuevo() {
  // Sirve para mostrar la notificación en vivo durante la demo
  const id = `demo-aviso-${Date.now()}`;
  await raiz.collection('publicaciones').doc(id).set(pub({
    tipo: 'cierre', colonia: null, titulo: 'Cierre temporal en calle Hidalgo',
    mensaje: 'Desfile escolar de 10:00 a 12:00 hrs. Usa Morelos como ruta alterna.',
    publicarEn: Timestamp.now(), caducaEn: en(0, 13, 0),
    datos: { categoria: 'Cierre temporal', lugar: 'Hidalgo entre Juárez y Allende', fecha: hoy, ruta: 'Por Morelos' },
  }));
  await raiz.collection('auditoria').add({ accion: 'Publicó cierre', detalle: 'Cierre temporal en calle Hidalgo', canal: 'publico', ...AUTOR, creadoEn: FieldValue.serverTimestamp() });
  console.log(`Aviso nuevo publicado (${id}). Si la app está abierta, debe sonar la notificación.`);
}

/** Aviso de AGUA nuevo, para que suene la notificación. Va a todo el
    municipio (colonia null) para que le llegue a cualquier vecino de la demo. */
async function avisoDeAgua(volvio) {
  const id = `demo-agua-${Date.now()}`;
  const mensaje = volvio
    ? `Se restableció el servicio del pozo ${POZO}. La presión se normaliza en 30 minutos.`
    : `Ya llegó la refacción de la bomba del pozo ${POZO}. El agua vuelve antes de lo previsto.`;
  await raiz.collection('publicaciones').doc(id).set(pub({
    tipo: 'agua', colonia: COLONIA_POZO, estado: volvio ? 'activo' : 'sin_servicio',
    titulo: volvio ? 'Ya hay agua' : 'El agua vuelve ~15:30',
    mensaje, horaEstimada: volvio ? null : '15:30',
    publicarEn: Timestamp.now(), caducaEn: en(0), notificar: true, datos: { pozo: POZO },
  }));
  const estadoPozo = {
    estado: volvio ? 'activo' : 'sin-servicio', mensaje: volvio ? '' : mensaje, horaEstimada: volvio ? null : '15:30',
    presion: volvio ? 2.6 : 0.6, actualizadoEn: Timestamp.now(),
  };
  await raiz.collection('agua').doc(hoy).set({
    pozos: { [POZO]: estadoPozo },
    colonias: porColonia(estadoPozo),
    incidencias: FieldValue.arrayUnion({
      hora: `${ahora.getHours()}:${String(ahora.getMinutes()).padStart(2, '0')}`,
      titulo: volvio ? 'Servicio restablecido' : 'Llegó la refacción', mensaje, colonia: null, pozo: POZO,
    }),
  }, { merge: true });
  await raiz.collection('auditoria').add({ accion: 'Publicó estado de agua', detalle: volvio ? 'Ya hay agua' : 'El agua vuelve ~15:30', canal: 'publico', ...AUTOR, creadoEn: FieldValue.serverTimestamp() });
  console.log(`Aviso de agua publicado (${id}). Con la app abierta debe sonar la notificación.`);
}

async function diaDeDemo() {
  const lote = db.batch();
  const corteDia = masDias(3);

  // 1 · Agua: sin servicio por falla, con hora de regreso
  // Avisos de agua viejos de corridas anteriores (--agua)
  const viejos = await raiz.collection('publicaciones').where('autorUid', '==', 'demo').get();
  viejos.docs.filter((d) => d.id.startsWith('demo-agua-') && d.id !== 'demo-agua-hoy').forEach((d) => lote.delete(d.ref));

  // 1 · Agua: el municipio tiene servicio; falla solo el pozo de Los Ángeles
  const mensajeAgua = `Falla en la bomba del pozo ${POZO}. Cuadrilla en sitio desde las 11:40.`;
  lote.set(raiz.collection('publicaciones').doc('demo-agua-hoy'), pub({
    tipo: 'agua', colonia: COLONIA_POZO, estado: 'sin_servicio', titulo: `Sin agua · pozo ${POZO}`,
    mensaje: mensajeAgua, horaEstimada: '16:00', publicarEn: hace(12), caducaEn: en(0), notificar: true,
    datos: { pozo: POZO },
  }));
  const fallaPozo = {
    estado: 'sin-servicio', mensaje: mensajeAgua, horaEstimada: '16:00',
    presion: 0.6, cobertura: '64%', actualizadoEn: hace(12),
  };
  lote.set(raiz.collection('agua').doc(hoy), {
    horario: '6:00 – 14:00 hrs', presion: 2.4, calidad: 'Óptima', cobertura: '98%',
    estado: 'activo', mensaje: '', horaEstimada: null, actualizadoEn: hace(35),
    pozos: { [POZO]: fallaPozo },
    colonias: porColonia(fallaPozo),
    incidencias: [
      { hora: '11:40', titulo: `Falla en la bomba del pozo ${POZO}`, mensaje: `Baja presión en ${DEL_POZO.join(', ')}.`, colonia: null, pozo: POZO },
      { hora: '12:05', titulo: 'Cuadrilla en sitio', mensaje: 'Revisan el motor de la bomba.', colonia: null, pozo: POZO },
      { hora: '12:30', titulo: 'Refacción en camino', mensaje: 'Regreso estimado del servicio a las 16:00.', colonia: null, pozo: POZO },
    ],
  });

  // 2 · Corte programado
  lote.set(raiz.collection('publicaciones').doc('demo-corte'), pub({
    tipo: 'corte', colonia: COLONIA, titulo: 'Cambio de tubería en calle Zaragoza',
    mensaje: 'Junta agua desde un día antes. El servicio vuelve a las 16:00.',
    publicarEn: hace(60 * 20), caducaEn: Timestamp.fromDate(new Date(`${dia(corteDia)}T16:00:00`)),
    datos: { titulo: 'Cambio de tubería en calle Zaragoza', fecha: dia(corteDia), horario: '8:00 a 16:00 hrs', mensaje: 'Junta agua desde un día antes.' },
  }));

  // 3 · Cierres viales (publicación + obras, como el panel)
  const cierres = [
    { id: 'demo-cierre-herrera', categoria: 'Cierre total', titulo: 'Calle Herrera I. Cairo cerrada', lugar: 'Herrera I. Cairo', detalle: 'Entre Morelos e Hidalgo por cambio de tubería.', hasta: dia(masDias(9)), ruta: 'Por Morelos', min: 60 * 5 },
    { id: 'demo-obra-zaragoza', categoria: 'Obra', titulo: 'Obra en Zaragoza', lugar: 'Zaragoza', detalle: 'Un carril cerrado de 8:00 a 18:00 hrs.', hasta: dia(masDias(4)), ruta: 'Por Hidalgo', min: 60 * 26 },
  ];
  for (const c of cierres) {
    lote.set(raiz.collection('publicaciones').doc(c.id), pub({
      tipo: 'cierre', titulo: c.titulo, mensaje: c.detalle, publicarEn: hace(c.min),
      caducaEn: Timestamp.fromDate(new Date(`${c.hasta}T23:59:00`)),
      datos: { categoria: c.categoria, lugar: c.lugar, fecha: hoy, hasta: c.hasta, ruta: c.ruta },
    }));
    lote.set(raiz.collection('obras').doc(c.id), {
      titulo: c.titulo, calle: c.lugar, tipo: c.categoria, descripcion: c.detalle, inicio: hoy, fin: c.hasta,
      rutaAlterna: c.ruta, geo: [], colonia: null, publicadaEn: hace(c.min), publicacionId: c.id,
    });
  }

  // 4 · Escuelas
  const escuelas = [
    { id: 'demo-esc-cbtis', escuela: 'CBTIS 247', categoria: 'Suspensión de clases', mensaje: 'Viernes sin clases por junta de consejo técnico escolar.', min: 60 * 3, dias: 2 },
    { id: 'demo-esc-sec20', escuela: 'Secundaria Federal 20', categoria: 'Aviso', mensaje: 'Entrega de boletas el lunes, de 9:00 a 13:00 hrs.', min: 60 * 24, dias: 4 },
  ];
  for (const e of escuelas) {
    lote.set(raiz.collection('publicaciones').doc(e.id), pub({
      tipo: 'escuela', titulo: `${e.escuela} · ${e.categoria}`, mensaje: e.mensaje,
      publicarEn: hace(e.min), caducaEn: en(e.dias), datos: { escuela: e.escuela, categoria: e.categoria, fecha: hoy },
    }));
  }
  lote.set(raiz.collection('config').doc('catalogos'), { escuelas: FieldValue.arrayUnion(...escuelas.map((e) => e.escuela)) }, { merge: true });

  // 5 · Basura
  lote.set(raiz.collection('publicaciones').doc('demo-basura'), pub({
    tipo: 'basura', titulo: 'Recolección especial de cacharros el sábado',
    mensaje: 'Saca muebles y electrodomésticos viejos antes de las 8:00. No se recogen escombros.',
    publicarEn: hace(90), caducaEn: en(3),
  }));

  // 6 · Lo que sale en «Actividad reciente» del panel
  const movs = [
    ['Publicó estado de agua', `Pozo ${POZO} · Sin servicio`, 12],
    ['Encoló notificación', `Vecinos de ${DEL_POZO.join(', ')}`, 12],
    ['Publicó aviso de basura', 'Recolección especial de cacharros', 90],
    ['Publicó escuela', 'CBTIS 247 · Suspensión de clases', 180],
    ['Publicó cierre', 'Calle Herrera I. Cairo cerrada', 300],
    ['Programó corte', 'Cambio de tubería en calle Zaragoza', 1200],
  ];
  movs.forEach(([accion, detalle, min], i) => lote.set(raiz.collection('auditoria').doc(`demo-mov-${i}`), {
    accion, detalle, canal: 'publico', ...AUTOR, creadoEn: hace(min),
  }));

  await lote.commit();
  console.log(`Día de demo publicado en ${aProduccion ? 'PRODUCCIÓN' : 'el emulador'}:`);
  console.log(`  agua/${hoy} · municipio con servicio · pozo ${POZO} SIN servicio (${DEL_POZO.join(', ')}), vuelve ~16:00`);
  console.log(`  corte ${dia(corteDia)} · 2 cierres · 2 avisos escolares · 1 aviso de basura`);
}

(aguaNueva ? avisoDeAgua(false) : aguaVolvio ? avisoDeAgua(true) : soloAviso ? avisoNuevo() : diaDeDemo()).catch((e) => { console.error('Falló:', e.message); process.exit(1); });
