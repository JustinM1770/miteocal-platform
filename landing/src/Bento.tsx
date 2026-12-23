import { useEffect, useLayoutEffect, useRef, useState, type CSSProperties, type ReactNode } from 'react';
import { createPortal } from 'react-dom';
import gsap from 'gsap';
import { Icono, type NombreIcono } from './Icono';
import { conTransicion } from './transicion';

type Celda = {
  id: string;
  clase: string;
  icono: NombreIcono;
  tono: 'azul' | 'naranja' | 'verde' | 'rojo' | 'neutro';
  kicker: string;
  titulo: string;
  texto: string;
  visual: ReactNode;
  detalle: { texto: string; puntos: string[]; imagen?: string };
};

const CELDAS: Celda[] = [
  {
    id: 'agua',
    clase: 'c-agua',
    icono: 'agua',
    tono: 'azul',
    kicker: 'Agua potable',
    titulo: '¿Hay agua hoy?',
    texto: 'El horario de tu colonia, los cortes programados y aviso cuando vuelve el servicio.',
    visual: <VisualAgua />,
    detalle: {
      texto:
        'Ya no tienes que llamar para saber si hay agua en tu colonia.',
      puntos: [
        'Horario de servicio por colonia y pozo que la abastece',
        'Cortes programados con día y hora, para juntar agua un día antes',
        'Aviso en el teléfono cuando se restablece el servicio',
      ],
      imagen: '/img/agua.webp',
    },
  },
  {
    id: 'reporte',
    clase: 'c-reporte',
    icono: 'camara',
    tono: 'naranja',
    kicker: 'Reporte ciudadano',
    titulo: 'Reporta con foto y folio',
    texto: 'Bache, fuga o luminaria: con foto, ubicación y seguimiento.',
    visual: <VisualReporte />,
    detalle: {
      texto:
        'Tu reporte llega al ayuntamiento con foto, ubicación y colonia, y ves en qué va sin tener que preguntar.',
      puntos: [
        'Bache, fuga de agua, luminaria, basura, drenaje y otros',
        'Foto y ubicación por GPS en un toque',
        'Folio y avance visibles en «Mis reportes»',
      ],
      imagen: '/img/servicios.webp',
    },
  },
  {
    id: 'avisos',
    clase: 'c-avisos',
    icono: 'campana',
    tono: 'rojo',
    kicker: 'Avisos',
    titulo: 'Avisos que sí llegan',
    texto: 'Protección Civil, cortes y cierres, directo al teléfono de la colonia afectada.',
    visual: <VisualAvisos />,
    detalle: {
      texto:
        'Un aviso publicado en el panel llega como notificación solo a quien le afecta, y se quita solo cuando vence.',
      puntos: [
        'Alertas de Protección Civil con recomendaciones',
        'Avisos por colonia o para todo el municipio',
        'Con fecha de vencimiento: la app no se llena de avisos viejos',
      ],
      imagen: '/img/avisos.webp',
    },
  },
  {
    id: 'basura',
    clase: 'c-basura',
    icono: 'basura',
    tono: 'verde',
    kicker: 'Recolección',
    titulo: '¿Cuándo pasa la basura?',
    texto: 'Los días y la hora de la ruta de tu colonia.',
    visual: <VisualBasura />,
    detalle: {
      texto: 'Cada colonia ve su propia ruta, sin buscar en el Facebook del ayuntamiento.',
      puntos: ['Días y horario por colonia', 'Avisos de retraso del camión', 'Reportar basura acumulada desde ahí mismo'],
    },
  },
  {
    id: 'cierres',
    clase: 'c-cierres',
    icono: 'cono',
    tono: 'naranja',
    kicker: 'Cierres y obras',
    titulo: 'Calles cerradas cerca',
    texto: 'Obras y cierres a menos de un kilómetro, con ruta alterna.',
    visual: <VisualCierres />,
    detalle: {
      texto: 'Antes de salir sabes qué calles evitar.',
      puntos: ['Cierres totales, parciales y temporales', 'Distancia desde tu casa', 'Ruta alterna sugerida'],
    },
  },
  {
    id: 'comercio',
    clase: 'c-comercio',
    icono: 'tienda',
    tono: 'neutro',
    kicker: 'Comercio local',
    titulo: 'Los negocios del pueblo',
    texto: 'Directorio con WhatsApp de cada negocio y pedidos a domicilio.',
    visual: <VisualComercio />,
    detalle: {
      texto: 'El dinero del pueblo se queda en el pueblo: la gente encuentra y le pide a los negocios de aquí.',
      puntos: [
        'Directorio por giro, con horario y calificación',
        'Contacto directo por WhatsApp',
        'Pedidos a domicilio de los negocios con tienda en línea',
      ],
      imagen: '/img/comercio.webp',
    },
  },
  {
    id: 'encuestas',
    clase: 'c-encuestas',
    icono: 'voto',
    tono: 'azul',
    kicker: 'Participación',
    titulo: 'La voz de la gente',
    texto: 'Encuestas con un voto por teléfono verificado.',
    visual: <VisualEncuesta />,
    detalle: {
      texto: 'El ayuntamiento pregunta y la gente contesta desde la app. Sin papeletas ni votos repetidos.',
      puntos: ['Un voto por teléfono verificado', 'Resultados al momento', 'Propuestas ciudadanas'],
    },
  },
];

const nombreVT = (id: string): CSSProperties => ({ viewTransitionName: `celda-${id}` }) as CSSProperties;

export function Bento() {
  const [abierta, setAbierta] = useState<string | null>(null);
  const celda = CELDAS.find((c) => c.id === abierta) ?? null;

  const abrir = (id: string) => conTransicion(() => setAbierta(id));
  const cerrar = () => conTransicion(() => setAbierta(null));

  useEffect(() => {
    if (!abierta) return;
    const tecla = (e: KeyboardEvent) => e.key === 'Escape' && cerrar();
    window.addEventListener('keydown', tecla);
    document.body.style.overflow = 'hidden';
    document.body.classList.add('con-detalle');
    return () => {
      window.removeEventListener('keydown', tecla);
      document.body.style.overflow = '';
      document.body.classList.remove('con-detalle');
    };
  }, [abierta]);

  return (
    <>
      <div className="bento">
        {CELDAS.map((c) => (
          <button
            key={c.id}
            type="button"
            className={`celda ${c.clase}`}
            style={abierta === c.id ? undefined : nombreVT(c.id)}
            onClick={() => abrir(c.id)}
            aria-haspopup="dialog"
          >
            <div className="celda-cabeza">
              <span className={`icono icono-${c.tono}`}>
                <Icono nombre={c.icono} tam={20} />
              </span>
              <span className="celda-abrir" aria-hidden="true">
                <Icono nombre="flecha" tam={16} />
              </span>
            </div>
            <div className="celda-visual">{c.visual}</div>
            <div className="celda-texto">
              <span className="kicker">{c.kicker}</span>
              <h3>{c.titulo}</h3>
              <p>{c.texto}</p>
            </div>
          </button>
        ))}
      </div>

      {/* En un portal: el contenedor del bento lleva filter/transform por la animación de enfoque,
          y eso volvería «fixed» relativo al bento en vez de a la pantalla. */}
      {celda && createPortal(
        <div className="detalle-fondo" onClick={cerrar}>
          <div
            className="detalle"
            role="dialog"
            aria-modal="true"
            aria-labelledby="detalle-titulo"
            style={nombreVT(celda.id)}
            onClick={(e) => e.stopPropagation()}
          >
            <button type="button" className="detalle-cerrar" onClick={cerrar} aria-label="Cerrar">
              <Icono nombre="cerrar" tam={18} />
            </button>
            <div className="detalle-cuerpo">
              <span className={`icono icono-${celda.tono}`}>
                <Icono nombre={celda.icono} tam={20} />
              </span>
              <span className="kicker">{celda.kicker}</span>
              <h3 id="detalle-titulo">{celda.titulo}</h3>
              <p className="detalle-bajada">{celda.detalle.texto}</p>
              <ul>
                {celda.detalle.puntos.map((p) => (
                  <li key={p}>{p}</li>
                ))}
              </ul>
            </div>
            {celda.detalle.imagen ? (
              <div className="detalle-telefono">
                <div className="telefono">
                  <img src={celda.detalle.imagen} alt={`Pantalla de la app: ${celda.titulo}`} />
                </div>
              </div>
            ) : (
              <div className="detalle-visual">{celda.visual}</div>
            )}
          </div>
        </div>,
        document.body,
      )}
    </>
  );
}

/* ── Fragmentos de interfaz dentro de cada celda ─────────────────────────── */

function VisualAgua() {
  return (
    <div className="v-agua-grupo">
      <div className="v-agua">
        <div className="v-agua-fila">
          <span className="kicker kicker-claro">Agua · Centro</span>
          <span className="v-pastilla">
            <i /> Servicio activo
          </span>
        </div>
        <strong>6:00 – 14:00</strong>
        <span className="v-agua-pie">Pozo El Salitre · actualizado hace 35 min</span>
      </div>
      <div className="v-corte">
        <span className="v-corte-dia">
          <small>Vie</small>25
        </span>
        <div>
          <strong>Corte programado</strong>
          <small>8:00 a 16:00 · cambio de tubería</small>
        </div>
      </div>
    </div>
  );
}

function VisualReporte() {
  const ref = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const ctx = gsap.context(() => {
      gsap.matchMedia().add('(prefers-reduced-motion: no-preference)', () => {
        gsap.fromTo(
          '.v-tramo i',
          { scaleX: 0 },
          {
            scaleX: 1,
            duration: 0.7,
            ease: 'power2.out',
            stagger: 0.55,
            repeat: -1,
            repeatDelay: 1.6,
            transformOrigin: 'left center',
          },
        );
      });
    }, ref);
    return () => ctx.revert();
  }, []);
  return (
    <div className="v-reporte" ref={ref}>
      <div className="v-reporte-fila">
        <span className="v-folio">TEC-4821</span>
        <span className="v-mini">Fuga de agua</span>
      </div>
      <div className="v-tramos">
        {['Recibido', 'En camino', 'Resuelto'].map((t) => (
          <div className="v-tramo" key={t}>
            <span>
              <i />
            </span>
            <small>{t}</small>
          </div>
        ))}
      </div>
    </div>
  );
}

function VisualAvisos() {
  const ref = useRef<HTMLDivElement>(null);
  const avisos = [
    { color: 'rojo', titulo: 'Calor de 38 °C esta tarde', sub: 'Protección Civil' },
    { color: 'azul', titulo: 'Corte de agua el viernes', sub: 'Agua · Centro' },
    { color: 'naranja', titulo: 'Calle Hidalgo cerrada', sub: 'Cierres viales' },
    { color: 'verde', titulo: 'El camión va 30 min tarde', sub: 'Basura · Ruta Centro' },
  ];
  useLayoutEffect(() => {
    const ctx = gsap.context(() => {
      gsap.matchMedia().add('(prefers-reduced-motion: no-preference)', () => {
        const items = gsap.utils.toArray<HTMLElement>('.v-aviso');
        const tl = gsap.timeline({ repeat: -1 });
        items.forEach((el, i) => {
          tl.fromTo(
            el,
            { y: 24, opacity: 0, scale: 0.96 },
            { y: 0, opacity: 1, scale: 1, duration: 0.6, ease: 'back.out(1.6)' },
            i * 0.9,
          );
        });
        tl.to(items, { opacity: 0, y: -10, duration: 0.4, stagger: 0.05 }, '+=1.8');
      });
    }, ref);
    return () => ctx.revert();
  }, []);
  return (
    <div className="v-avisos" ref={ref}>
      {avisos.map((a) => (
        <div className="v-aviso" key={a.titulo}>
          <i className={`punto punto-${a.color}`} />
          <div>
            <strong>{a.titulo}</strong>
            <small>{a.sub}</small>
          </div>
        </div>
      ))}
    </div>
  );
}

function VisualBasura() {
  const dias = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  return (
    <div className="v-basura">
      {dias.map((d, i) => (
        <span key={i} className={i === 1 || i === 4 ? 'activo' : ''}>
          {d}
        </span>
      ))}
      <small>Martes y viernes · 7:00</small>
    </div>
  );
}

function VisualCierres() {
  return (
    <svg className="v-cierres" viewBox="0 0 200 90" aria-hidden="true">
      <path d="M0 30h200M0 70h200M60 0v90M140 0v90" />
      <path className="cerrado" d="M60 30h80" />
      <path className="alterna" d="M60 30V70h80V30" />
      <circle className="casa" cx="26" cy="70" r="6" />
    </svg>
  );
}

function VisualComercio() {
  const negocios = [
    ['Pizzería La Plaza', 'Abierto · 4.8'],
    ['Tacos El Portal', 'Abierto · 4.9'],
    ['Farmacia del Centro', 'Abierto · 4.8'],
  ];
  return (
    <div className="v-comercio">
      {negocios.map(([n, s]) => (
        <div key={n} className="v-negocio">
          <i />
          <div>
            <strong>{n}</strong>
            <small>{s}</small>
          </div>
          <span className="v-wa">
            <Icono nombre="mensaje" tam={13} />
          </span>
        </div>
      ))}
    </div>
  );
}

function VisualEncuesta() {
  const opciones: [string, number][] = [
    ['Hidalgo', 46],
    ['Morelos', 31],
    ['Zaragoza', 23],
  ];
  return (
    <div className="v-encuesta">
      {opciones.map(([o, p]) => (
        <div key={o} className="v-opcion">
          <span style={{ width: `${p}%` }} />
          <small>{o}</small>
          <small>{p}%</small>
        </div>
      ))}
    </div>
  );
}
