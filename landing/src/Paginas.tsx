import type { ReactNode } from 'react';
import { CONTACTO } from './config';
import { Enlace } from './App';

/** Marca lo que falta llenar antes de publicar. */
function Pendiente({ children }: { children: ReactNode }) {
  return <span className="pendiente">{children}</span>;
}

const correo = CONTACTO.correo || <Pendiente>[correo de contacto]</Pendiente>;

/**
 * Aviso de privacidad integral (LFPDPPP). Describe lo que la app guarda hoy.
 * BORRADOR: debe revisarlo un abogado y llenarse lo marcado antes de publicar.
 */
export function Privacidad() {
  return (
    <article className="documento">
      <div className="borrador">
        Borrador para revisión legal. Lo marcado en amarillo falta por llenar antes de publicar.
      </div>
      <span className="kicker">Legal</span>
      <h1>Aviso de privacidad</h1>
      <p className="fecha">
        Última actualización: <Pendiente>[fecha de publicación]</Pendiente>
      </p>

      <h2>Quién es responsable de tus datos</h2>
      <p>
        <Pendiente>[Nombre completo o razón social]</Pendiente>, con domicilio en{' '}
        <Pendiente>[domicilio]</Pendiente>, es responsable del tratamiento de los datos personales que
        se recaban a través de la app Nodex y de este sitio. Para cualquier asunto de privacidad puedes
        escribir a {correo}.
      </p>

      <h2>Qué datos recabamos</h2>
      <ul>
        <li>
          <strong>Para crear tu cuenta:</strong> nombre, número de teléfono (lo verificamos con un código
          por SMS), dirección y colonia.
        </li>
        <li>
          <strong>Cuando haces un reporte:</strong> el tipo de falla, tu descripción, la foto que tomes y,
          si lo autorizas, la ubicación de tu teléfono en ese momento.
        </li>
        <li>
          <strong>Cuando participas:</strong> tus votos en encuestas y certámenes y las propuestas que
          envíes.
        </li>
        <li>
          <strong>Datos técnicos:</strong> información de fallas de la app (modelo de teléfono, versión del
          sistema y del error) para poder corregirlas.
        </li>
      </ul>
      <p>No recabamos datos personales sensibles.</p>

      <h2>Para qué los usamos</h2>
      <p>Finalidades necesarias para darte el servicio:</p>
      <ul>
        <li>Verificar que eres una persona real y que tu cuenta es tuya.</li>
        <li>Mostrarte la información de tu colonia: agua, basura, avisos y cierres.</li>
        <li>Hacer llegar tus reportes al ayuntamiento y avisarte de su avance.</li>
        <li>Contar un solo voto por teléfono en encuestas y certámenes.</li>
        <li>Corregir fallas y mantener la app segura.</li>
      </ul>
      <p>
        No usamos tus datos para publicidad ni los vendemos. Si en el futuro quisiéramos usarlos para algo
        distinto, te lo pediremos antes.
      </p>

      <h2>Con quién los compartimos</h2>
      <ul>
        <li>
          <strong>El ayuntamiento de tu municipio</strong>, solo con tus reportes (incluidos tu nombre,
          teléfono, dirección, foto y ubicación) para que pueda atenderlos y contactarte.
        </li>
        <li>
          <strong>Proveedores que nos dan servicio</strong>, como Google Firebase (almacenamiento,
          verificación por SMS y reporte de fallas), que solo tratan los datos por nuestra cuenta.
        </li>
        <li>Autoridades, cuando una ley nos obligue.</li>
      </ul>

      <h2>Tus derechos</h2>
      <p>
        Puedes acceder a tus datos, corregirlos, cancelarlos u oponerte a su uso (derechos ARCO), y
        revocar tu consentimiento. Desde la app puedes cambiar tus datos en <em>Mi perfil</em> y borrar
        tu cuenta en <em>Mi perfil → Eliminar mi cuenta</em>. Para cualquier otra solicitud escribe a{' '}
        {correo} con tu nombre, tu número de teléfono y lo que necesitas; te respondemos en un plazo
        máximo de 20 días hábiles.
      </p>

      <h2>Cambios a este aviso</h2>
      <p>Si este aviso cambia, lo publicaremos en esta página y te lo avisaremos en la app.</p>
    </article>
  );
}

export function Soporte() {
  const ayuda: [string, string][] = [
    [
      '¿Cómo hago un reporte?',
      'En la pestaña Servicios, elige el tipo de falla, agrega una foto y tu ubicación si quieres, y toca «Enviar reporte». Te damos un folio.',
    ],
    ['¿Cómo veo en qué va mi reporte?', 'En Mi perfil → Mis reportes. Ahí ves cada folio y su avance.'],
    [
      '¿Cómo cambio mi colonia?',
      'En Mi perfil → Mi colonia. La información de agua, basura y avisos cambia a la de tu nueva colonia.',
    ],
    ['No me llegan los avisos', 'Revisa en los ajustes de tu teléfono que las notificaciones de Nodex estén permitidas.'],
    ['¿Cómo borro mi cuenta?', 'En Mi perfil → Eliminar mi cuenta. Se borran tus datos de la app.'],
  ];
  return (
    <article className="documento">
      <span className="kicker">Ayuda</span>
      <h1>Soporte</h1>
      <p className="fecha">Respuestas rápidas para usar la app.</p>
      {ayuda.map(([p, r]) => (
        <div className="caja" key={p}>
          <h2 className="caja-titulo">{p}</h2>
          <p>{r}</p>
        </div>
      ))}
      <h2>¿Algo más?</h2>
      <p>
        Escríbenos a {correo}
        {CONTACTO.whatsapp ? ` o por WhatsApp al ${CONTACTO.whatsapp}` : ''}. Si tu duda es sobre un
        servicio del municipio (agua, basura, alumbrado), lo más rápido es hacer un reporte desde la app.
      </p>
      <p>
        Consulta también nuestro <Enlace a="/aviso-de-privacidad">aviso de privacidad</Enlace>.
      </p>
    </article>
  );
}
