import 'modelos/agua.dart';
import 'modelos/aviso.dart';
import 'modelos/colonia.dart';
import 'modelos/contacto.dart';
import 'modelos/contenido.dart';
import 'modelos/encuesta.dart';
import 'modelos/municipio.dart';
import 'modelos/noticia.dart';
import 'modelos/pedido.dart';
import 'modelos/perfil.dart';
import 'modelos/propuesta.dart';
import 'modelos/regalo.dart';
import 'modelos/reporte.dart';

/// Cual municipio atiende este build. Es el unico valor de arranque que la
/// app conoce; todo lo demas —nombre, colores, modulos— sale de los datos.
///
///   flutter run --dart-define=MUNICIPIO_ID=teocaltiche
const String municipioId = String.fromEnvironment(
  'MUNICIPIO_ID',
  defaultValue: 'teocaltiche',
);

String hoy() {
  final d = DateTime.now();
  final mes = d.month.toString().padLeft(2, '0');
  final dia = d.day.toString().padLeft(2, '0');
  return '${d.year}-$mes-$dia';
}

/// Todo lo que la app lee o escribe pasa por aqui. Hay dos implementaciones:
///
/// - [RepositorioFirestore]: datos reales en municipios/{municipioId}/...
/// - [RepositorioDemo]: datos de ejemplo en memoria, para correr la app sin
///   Firebase (desarrollo, pruebas y el demo del hackathon).
///
/// Las pantallas solo conocen esta interfaz; cambiar de fuente no las toca.
abstract class Repositorio {
  Stream<Municipio?> municipio();

  /// Lista de municipios dados de alta en el sistema (para el selector demo/multi-municipio).
  Future<List<Municipio>> municipiosDisponibles();

  /// Cambia el municipio activo para cargar sus configuraciones, temas y módulos.
  void cambiarMunicipio(String id);

  /// Estado del agua de hoy. null si el municipio todavia no lo publico —
  /// la pantalla debe saber verse bien sin dato.
  /// Estado del agua de hoy para [colonia]: lo de su colonia, si no lo de
  /// su pozo, si no lo general del municipio.
  Stream<EstadoAgua?> aguaDeHoy({Colonia? colonia});

  Future<List<Colonia>> colonias();

  Stream<List<Noticia>> noticias({int max = 10});

  /// Avisos vigentes de los cuatro servicios (agua, basura, cierres,
  /// escuelas), los más recientes primero. Salen de lo que publica el panel.
  Stream<List<Aviso>> avisos();

  Future<List<ContactoEmergencia>> emergencias();

  /// Registra el reporte y devuelve su folio de seguimiento.
  Future<Reporte> enviarReporte(NuevoReporte nuevo, Perfil autor);

  /// Los reportes de quien usa este teléfono, el más reciente primero. Se
  /// actualiza solo cuando el municipio responde.
  Stream<List<Reporte>> misReportes();

  /// Termina la sesión del vecino en este teléfono.
  Future<void> cerrarSesion();

  /// Elimina la cuenta: quita nombre, teléfono y dirección de los reportes
  /// enviados y borra el acceso. El reporte en sí se conserva sin dueño,
  /// porque es el registro de una falla en la calle.
  Future<void> borrarMisDatos();

  // ── 02 · Noticias y comunidad
  Future<List<AvisoParroquial>> avisosParroquiales();
  Future<List<Esquela>> esquelas();

  // ── 03 · Comercio y empleo (06 usa los que envian al extranjero)
  Future<List<Comercio>> comercios();

  /// Negocios que reciben pedidos desde la app (los opera qboard.mx).
  Future<List<Tienda>> tiendasEnLinea();

  /// Solo los que pagan por aparecer primero.
  Future<List<Comercio>> destacados();

  /// Si el municipio tiene ley seca activa (no se vende alcohol).
  Future<LeySeca> leySeca();
  Future<List<Vacante>> vacantes();
  Future<List<Clasificado>> clasificados();

  // ── Publicar desde la app: el municipio revisa antes de que salga
  Future<void> enviarPropuesta(NuevaPropuesta nueva, Perfil autor);

  /// Lo que ha mandado el vecino, lo más reciente primero, con su estado.
  Stream<List<Propuesta>> misPropuestas();

  /// Quita la propuesta y, si ya estaba publicado, también el anuncio.
  Future<void> quitarPropuesta(Propuesta p);

  // ── Encuestas
  /// Las abiertas, de la más nueva a la más vieja.
  Future<List<Encuesta>> encuestas();

  /// Índice de la opción que eligió el vecino, o null si no ha votado.
  Future<int?> miVotoEncuesta(String encuestaId);

  /// Un voto por vecino: un segundo intento falla.
  Future<void> votarEncuesta(String encuestaId, int opcion, {String? colonia});

  // ── 05 · Feria
  Future<List<EventoFeria>> eventosFeria();

  /// Compra SIMULADA (sin cobro real). Devuelve el pase con su QR.
  Future<Pase> comprarBoleto(EventoFeria evento, Perfil comprador);
  Future<List<Pase>> misPases(Perfil vecino);

  /// Candidatas de 'reina' o 'miss'.
  Future<List<Candidata>> candidatas(String certamen);

  /// Un voto gratis por vecino y certamen; votar de nuevo lo cambia.
  Future<void> votar(Candidata candidata, Perfil vecino);

  /// Id de la candidata por la que voto el vecino, o null.
  Future<String?> miVoto(String certamen, Perfil vecino);

  // ── 06 · Paisanos
  Future<Transmision?> transmisionEnVivo();
  Future<ComunidadPaisana?> comunidadPaisana();
  Future<List<TramitePaisano>> tramitesPaisanos();

  /// «Mándale a tu familia»: lo que los negocios del pueblo venden para
  /// entregar a la familia del paisano. El pago es simulado.
  Future<List<Regalo>> regalos();

  // ── 13 · Agua (detalle del dia y cortes)
  /// Qué ha pasado hoy con el agua de esa colonia (su pozo o todo el municipio).
  Future<List<PasoBitacora>> bitacoraAgua({Colonia? colonia});
  Future<List<CorteProgramado>> cortesProgramados();

  // ── 14 · Basura en vivo
  Future<RutaBasura?> rutaBasura(String coloniaId);

  // ── 15 · Cierres y obras
  Future<List<Cierre>> cierres();

  // ── 16 · Escuelas
  Future<List<Escuela>> escuelas();
  Future<List<AvisoEscolar>> avisosEscolares();
}
