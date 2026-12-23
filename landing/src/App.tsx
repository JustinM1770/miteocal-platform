import { useEffect, useState, type MouseEvent, type ReactNode } from 'react';
import { Landing } from './Landing';
import { Privacidad, Soporte } from './Paginas';
import { conTransicion } from './transicion';

/** Tres páginas: no hace falta un router completo. */
const RUTAS = ['/', '/aviso-de-privacidad', '/soporte'] as const;
type Ruta = (typeof RUTAS)[number];

const leerRuta = (): Ruta => {
  const p = window.location.pathname.replace(/\/+$/, '') || '/';
  return (RUTAS as readonly string[]).includes(p) ? (p as Ruta) : '/';
};

let navegarGlobal: (ruta: Ruta, ancla?: string) => void = () => {};

/** Enlace interno: cambia de página con View Transition, sin recargar. */
export function Enlace({
  a,
  ancla,
  className,
  children,
}: {
  a: Ruta;
  ancla?: string;
  className?: string;
  children: ReactNode;
}) {
  const href = a + (ancla ? `#${ancla}` : '');
  const alTocar = (e: MouseEvent) => {
    if (e.metaKey || e.ctrlKey || e.shiftKey) return;
    e.preventDefault();
    navegarGlobal(a, ancla);
  };
  return (
    <a href={href} className={className} onClick={alTocar}>
      {children}
    </a>
  );
}

export function App() {
  const [ruta, setRuta] = useState<Ruta>(leerRuta);

  useEffect(() => {
    navegarGlobal = (nueva, ancla) => {
      const destino = nueva + (ancla ? `#${ancla}` : '');
      if (nueva === ruta && ancla) {
        history.pushState(null, '', destino);
        document.getElementById(ancla)?.scrollIntoView({ behavior: 'smooth' });
        return;
      }
      history.pushState(null, '', destino);
      conTransicion(() => {
        setRuta(nueva);
        if (ancla) requestAnimationFrame(() => document.getElementById(ancla)?.scrollIntoView());
        else window.scrollTo(0, 0);
      });
    };
    const atras = () => conTransicion(() => setRuta(leerRuta()));
    window.addEventListener('popstate', atras);
    return () => window.removeEventListener('popstate', atras);
  }, [ruta]);

  useEffect(() => {
    document.title =
      ruta === '/aviso-de-privacidad'
        ? 'Aviso de privacidad · Nodex'
        : ruta === '/soporte'
          ? 'Soporte · Nodex'
          : 'Nodex · La app de tu municipio';
  }, [ruta]);

  return (
    <>
      <Nav />
      <main className="pagina">
        {ruta === '/' && <Landing />}
        {ruta === '/aviso-de-privacidad' && <Privacidad />}
        {ruta === '/soporte' && <Soporte />}
      </main>
      <Pie />
    </>
  );
}

function Nav() {
  return (
    <header className="nav">
      <div className="envoltura">
        <Enlace a="/" className="marca">
          Nodex<span>.</span>
        </Enlace>
        <nav className="nav-enlaces" aria-label="Secciones">
          <Enlace a="/" ancla="que-hace">Qué hace</Enlace>
          <Enlace a="/" ancla="paisanos">Paisanos</Enlace>
          <Enlace a="/" ancla="preguntas">Preguntas</Enlace>
        </nav>
        <Enlace a="/" ancla="descargar" className="boton boton-negro boton-chico">
          Descargar
        </Enlace>
      </div>
    </header>
  );
}

function Pie() {
  return (
    <footer className="pie">
      <div className="envoltura">
        <span className="marca marca-chica">
          Nodex<span>.</span>
        </span>
        <span>Hecha en Los Altos de Jalisco · © {new Date().getFullYear()}</span>
        <nav aria-label="Legal">
          <Enlace a="/aviso-de-privacidad">Aviso de privacidad</Enlace>
          <Enlace a="/soporte">Soporte</Enlace>
        </nav>
      </div>
    </footer>
  );
}
