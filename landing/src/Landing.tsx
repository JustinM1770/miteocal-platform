import { useLayoutEffect, useRef } from 'react';
import gsap from 'gsap';
import { ScrollTrigger } from 'gsap/ScrollTrigger';
import { Bento } from './Bento';
import { enlaceAyuntamientos, hayTiendas, TIENDAS } from './config';
import { Icono, type NombreIcono } from './Icono';

gsap.registerPlugin(ScrollTrigger);

const LINEAS = [
  ['La', 'app', 'de', 'tu', 'municipio,'],
  ['en', 'tu', 'teléfono.'],
];

const FRASE =
  'Ya no tienes que llamar al ayuntamiento para saber si hay agua, cuándo pasa la basura o en qué va tu reporte.';

export function Landing() {
  const raiz = useRef<HTMLDivElement>(null);

  useLayoutEffect(() => {
    const ctx = gsap.context(() => {
      const mm = gsap.matchMedia();
      mm.add('(prefers-reduced-motion: no-preference)', () => {
        // Entrada del hero: de borroso a nítido
        gsap.from('.hero-entra', {
          y: 18,
          opacity: 0,
          filter: 'blur(10px)',
          duration: 1.1,
          ease: 'power3.out',
          stagger: 0.09,
          delay: 0.05,
        });
        gsap.from('.palabra > span', {
          yPercent: 110,
          filter: 'blur(8px)',
          duration: 1.1,
          ease: 'expo.out',
          stagger: 0.045,
          delay: 0.15,
        });

        // Teléfonos del hero: suben juntos y se abren al bajar
        gsap.from('.escenario .telefono', {
          y: 120,
          opacity: 0,
          duration: 1.4,
          ease: 'expo.out',
          stagger: 0.1,
          delay: 0.35,
        });
        gsap
          .timeline({ scrollTrigger: { trigger: '.escenario', start: 'top 75%', end: 'center 35%', scrub: 0.6 } })
          .fromTo('.escenario .izq', { xPercent: 40, rotate: 0 }, { xPercent: 0, rotate: -5, ease: 'none' }, 0)
          .fromTo('.escenario .der', { xPercent: -40, rotate: 0 }, { xPercent: 0, rotate: 5, ease: 'none' }, 0)
          .fromTo('.escenario .centro', { scale: 0.94 }, { scale: 1, ease: 'none' }, 0);

        // Cada bloque se enfoca al entrar a pantalla
        gsap.utils.toArray<HTMLElement>('.enfoca').forEach((el) => {
          gsap.fromTo(
            el,
            { opacity: 0, y: 40, filter: 'blur(14px)' },
            {
              opacity: 1,
              y: 0,
              filter: 'blur(0px)',
              ease: 'none',
              scrollTrigger: { trigger: el, start: 'top 95%', end: 'top 65%', scrub: 0.5 },
            },
          );
        });

        // La frase grande se va encendiendo palabra por palabra
        gsap.fromTo(
          '.frase span',
          { opacity: 0.14 },
          {
            opacity: 1,
            ease: 'none',
            stagger: 0.1,
            scrollTrigger: { trigger: '.frase', start: 'top 80%', end: 'bottom 45%', scrub: true },
          },
        );

        // Píldora fija: aparece al dejar el hero y se esconde al llegar a la sección de descarga
        gsap.fromTo(
          '.pildora',
          { yPercent: 160, opacity: 0 },
          {
            yPercent: 0,
            opacity: 1,
            duration: 0.5,
            ease: 'power3.out',
            scrollTrigger: {
              trigger: '.escenario',
              start: 'center 40%',
              endTrigger: '#descargar',
              end: 'top 85%',
              toggleActions: 'play reverse play reverse',
            },
          },
        );
      });
    }, raiz);
    return () => ctx.revert();
  }, []);

  return (
    <div ref={raiz}>
      <Hero />
      <section className="seccion">
        <p className="frase envoltura-angosta" aria-label={FRASE}>
          {FRASE.split(' ').map((p, i) => (
            <span key={i} aria-hidden="true">
              {p}{' '}
            </span>
          ))}
        </p>
      </section>
      <section id="que-hace" className="seccion">
        <div className="envoltura">
          <Titulo
            titulo="¿Qué hace?"
            bajada="Lo que preguntas todos los días, contestado en la app. Toca cualquier tarjeta para ver más."
          />
          <div className="enfoca">
            <Bento />
          </div>
        </div>
      </section>
      <Paisanos />
      <Preguntas />
      <Descargar />
      <Pildora />
    </div>
  );
}

function Titulo({ titulo, bajada }: { titulo: string; bajada?: string }) {
  return (
    <div className="titulo-seccion enfoca">
      <h2>{titulo}</h2>
      {bajada && <p>{bajada}</p>}
    </div>
  );
}

function Hero() {
  return (
    <section className="hero">
      <div className="envoltura hero-texto">
        <img className="hero-icono hero-entra" src="/img/icono-180.png" alt="" width={64} height={64} />
        <h1 aria-label={LINEAS.flat().join(' ')}>
          {LINEAS.map((linea, l) => (
            <span className="linea" key={l} aria-hidden="true">
              {linea.map((p, i) => (
                <span className="palabra" key={i}>
                  <span>{p}</span>
                </span>
              ))}
            </span>
          ))}
        </h1>
        <p className="bajada hero-entra">
          Agua, basura, reportes y avisos del ayuntamiento en un solo lugar. Para que sepas qué pasa en tu colonia sin
          tener que preguntar.
        </p>
        <div className="acciones hero-entra">
          <a className="boton boton-blanco" href="#que-hace">
            Ver qué hace
          </a>
          <a className="boton boton-negro" href="#descargar">
            Descargar la app
          </a>
        </div>
      </div>
      <div className="escenario" aria-hidden="true">
        <div className="telefono izq">
          <img src="/img/servicios.webp" alt="" />
        </div>
        <div className="telefono centro">
          <img src="/img/inicio.webp" alt="" />
        </div>
        <div className="telefono der">
          <img src="/img/comercio.webp" alt="" />
        </div>
      </div>
      <p className="pie-foto">Pantallas reales de la app con datos de ejemplo.</p>
    </section>
  );
}

function Paisanos() {
  const puntos: [NombreIcono, string, string][] = [
    ['regalo', 'Mándale algo a tu familia', 'Flores, pastel o despensa de negocios del pueblo, entregados en su casa.'],
    ['dolar', 'Precios en dólares', 'Si tu teléfono es de Estados Unidos, ves los precios en dólares.'],
    ['mundo', 'Cerca aunque estés lejos', 'Avisos, noticias y transmisiones de lo que pasa en el pueblo.'],
  ];
  return (
    <section id="paisanos" className="seccion">
      <div className="envoltura">
        <Titulo
          titulo="¿Vives del otro lado?"
          bajada="La app también es para los paisanos: te mantiene cerca del pueblo y de tu familia."
        />
        <div className="paisanos enfoca">
          <div className="paisanos-telefono">
            <div className="telefono">
              <img src="/img/paisano.webp" alt="Pantalla de inicio con la tarjeta Mándale a tu familia" />
            </div>
          </div>
          <ul className="lista-paisanos">
            {puntos.map(([icono, titulo, texto]) => (
              <li key={titulo}>
                <span className="icono">
                  <Icono nombre={icono} tam={20} />
                </span>
                <div>
                  <strong>{titulo}</strong>
                  <span>{texto}</span>
                </div>
              </li>
            ))}
          </ul>
        </div>
      </div>
    </section>
  );
}

function Preguntas() {
  const preguntas: [string, string][] = [
    ['¿En qué teléfonos funciona?', 'En iPhone y en Android.'],
    [
      '¿Para qué me piden mi número?',
      'Para reportar o votar en una encuesta verificas tu número con un SMS. Así cada reporte y cada voto es de una persona real.',
    ],
    [
      '¿Qué pasa si no tengo internet?',
      'La app te muestra lo último que tenía guardado y te avisa que no hay conexión. Cuando vuelve la señal se actualiza sola.',
    ],
    [
      '¿Qué hacen con mis datos?',
      'Solo se usan para atender tus reportes y mandarte avisos de tu colonia. No se venden ni se usan para publicidad, y puedes borrar tu cuenta desde la app.',
    ],
    [
      '¿Ya está en mi municipio?',
      'Estamos empezando en Los Altos de Jalisco. Si tu municipio todavía no está, cuéntale a tu ayuntamiento.',
    ],
  ];
  return (
    <section id="preguntas" className="seccion">
      <div className="envoltura-angosta">
        <Titulo titulo="Preguntas frecuentes" />
        <div className="preguntas enfoca">
          {preguntas.map(([p, r]) => (
            <details key={p}>
              <summary>{p}</summary>
              <p>{r}</p>
            </details>
          ))}
        </div>
      </div>
    </section>
  );
}

function Tiendas() {
  if (!hayTiendas()) {
    return <span className="boton boton-blanco boton-pendiente">Muy pronto en App Store y Google Play</span>;
  }
  return (
    <>
      {TIENDAS.appStore && (
        <a className="boton boton-negro" href={TIENDAS.appStore}>
          Descargar en App Store
        </a>
      )}
      {TIENDAS.googlePlay && (
        <a className="boton boton-negro" href={TIENDAS.googlePlay}>
          Descargar en Google Play
        </a>
      )}
    </>
  );
}

function Descargar() {
  const ayuntamientos = enlaceAyuntamientos();
  return (
    <section id="descargar" className="descargar">
      <div className="envoltura-angosta enfoca">
        <img className="hero-icono" src="/img/icono-180.png" alt="" width={72} height={72} />
        <h2>Tu municipio, a un toque.</h2>
        <p>Descárgala, elige tu colonia y listo.</p>
        <div className="acciones">
          <Tiendas />
        </div>
        {ayuntamientos && (
          <p className="ayuntamientos">
            ¿Trabajas en un ayuntamiento? <a href={ayuntamientos}>Escríbenos</a>
          </p>
        )}
      </div>
    </section>
  );
}

function Pildora() {
  return (
    <div className="pildora" role="navigation" aria-label="Accesos rápidos">
      <a href="#que-hace">Ver qué hace</a>
      <a className="pildora-principal" href="#descargar">
        Descargar la app
      </a>
    </div>
  );
}
