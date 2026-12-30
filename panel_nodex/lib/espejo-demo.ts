import { getApps, initializeApp, type FirebaseApp } from "firebase/app";
import { getAuth, signInWithEmailAndPassword } from "firebase/auth";
import { getFirestore, type Firestore } from "firebase/firestore";

/* Espejo de la cuenta de prueba.

   La cuenta de prueba recorre el panel con datos de ejemplo en memoria. Para
   la presentación, lo que PUBLICA (avisos de agua, cortes, cierres, escuelas,
   basura) también se escribe en el Firebase real con una cuenta de
   funcionario de demostración, así le llega al teléfono del vecino.

   Esa cuenta se crea con backend/seed/crear-funcionario.js y su contraseña va
   en NEXT_PUBLIC_DEMO_CLAVE. Es pública a propósito (va en el navegador): por
   eso es solo «funcionario» y conviene darla de baja después del evento. */

const config = {
  apiKey: process.env.NEXT_PUBLIC_FIREBASE_API_KEY,
  authDomain: process.env.NEXT_PUBLIC_FIREBASE_AUTH_DOMAIN,
  projectId: process.env.NEXT_PUBLIC_FIREBASE_PROJECT_ID,
  storageBucket: process.env.NEXT_PUBLIC_FIREBASE_STORAGE_BUCKET,
  messagingSenderId: process.env.NEXT_PUBLIC_FIREBASE_MESSAGING_SENDER_ID,
  appId: process.env.NEXT_PUBLIC_FIREBASE_APP_ID,
};
const CORREO = process.env.NEXT_PUBLIC_DEMO_CORREO || "demo@nodex.mx";
const CLAVE = process.env.NEXT_PUBLIC_DEMO_CLAVE || "";

/** Municipio al que escribe la cuenta de prueba */
export const MUNICIPIO_ESPEJO = process.env.NEXT_PUBLIC_MUNICIPIO_ID || "teocaltiche";
/** Interruptor para apagar el espejo sin borrar la cuenta de prueba:
 *  NEXT_PUBLIC_ESPEJO_DEMO=no en Vercel → la demo sigue, pero ya no escribe en Firebase. */
export const espejoEncendido = process.env.NEXT_PUBLIC_ESPEJO_DEMO !== "no";
export const espejoDisponible = Boolean(espejoEncendido && config.apiKey && config.projectId && CLAVE);

let conexion: Promise<{ db: Firestore; uid: string }> | null = null;

/** Sesión de la cuenta de demostración en una app de Firebase aparte */
export function conectarEspejo() {
  if (!espejoDisponible) return Promise.reject(new Error("Falta NEXT_PUBLIC_DEMO_CLAVE"));
  conexion ??= (async () => {
    const app: FirebaseApp = getApps().find((a) => a.name === "espejo") ?? initializeApp(config as Required<typeof config>, "espejo");
    const auth = getAuth(app);
    const u = auth.currentUser ?? (await signInWithEmailAndPassword(auth, CORREO, CLAVE)).user;
    return { db: getFirestore(app), uid: u.uid };
  })().catch((e) => { conexion = null; throw e; });
  return conexion;
}
