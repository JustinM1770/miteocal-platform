package mx.miteocal.app.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Color
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.util.Calendar
import mx.miteocal.app.MainActivity
import mx.miteocal.app.R
import org.json.JSONObject

/*
 * Widgets de la pantalla de inicio: «Hoy en mi colonia», «Basura» y
 * «Protección Civil». La app les deja un resumen en JSON
 * (lib/nucleo/servicios/widgets_inicio.dart) y aquí solo se dibuja. El día
 * de la basura («Hoy», «Mañana», «El jueves») se calcula al dibujar, así que
 * sigue siendo correcto aunque la app no se abra.
 */

private const val CLAVE = "resumen"
private val NOMBRES = listOf("lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo")

internal data class Alerta(val nivel: String, val titulo: String, val texto: String) {
  val fondo get() = if (nivel == "Aviso") R.drawable.widget_naranja else R.drawable.widget_rojo
}

internal data class Resumen(
    val colonia: String,
    val alerta: Alerta?,
    val aguaEstado: String,
    val aguaHorario: String,
    val aguaVuelve: String?,
    val dias: List<Int>,
    val hora: String,
) {
  companion object {
    fun de(datos: SharedPreferences): Resumen? {
      val json = datos.getString(CLAVE, null) ?: return null
      return try {
        val o = JSONObject(json)
        val a = o.optJSONObject("alerta")
        val agua = o.optJSONObject("agua") ?: JSONObject()
        val basura = o.optJSONObject("basura") ?: JSONObject()
        val dias = basura.optJSONArray("dias")
        Resumen(
            colonia = o.optString("colonia").removePrefix("Teocaltiche "),
            alerta = a?.let { Alerta(it.optString("nivel", "Alerta"), it.optString("titulo"), it.optString("texto")) },
            aguaEstado = agua.optString("estado"),
            aguaHorario = agua.optString("horario"),
            aguaVuelve = agua.optString("vuelve").takeIf { it.isNotEmpty() && it != "null" },
            dias = if (dias == null) emptyList() else (0 until dias.length()).map { dias.optInt(it) },
            hora = basura.optString("hora"),
        )
      } catch (e: Exception) {
        null
      }
    }
  }
}

/** 1 = lunes … 7 = domingo */
private fun hoy(): Int = (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1

private fun proximaPasada(dias: List<Int>): String? {
  if (dias.isEmpty()) return null
  val h = hoy()
  for (i in 0 until 7) {
    val d = (h - 1 + i) % 7 + 1
    if (d in dias) return when (i) {
      0 -> "Hoy"
      1 -> "Mañana"
      else -> "El ${NOMBRES[d - 1]}"
    }
  }
  return null
}

private fun color(context: Context, id: Int) = context.getColor(id)

/** Lo común: tocar abre la app; estilo normal sin alerta. */
private fun base(context: Context): RemoteViews {
  val v = RemoteViews(context.packageName, R.layout.widget_nodex)
  v.setOnClickPendingIntent(R.id.raiz, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
  v.setInt(R.id.raiz, "setBackgroundResource", R.drawable.widget_fondo)
  v.setTextColor(R.id.etiqueta, color(context, R.color.widget_secundario))
  v.setTextColor(R.id.titulo, color(context, R.color.widget_texto))
  v.setTextColor(R.id.detalle, color(context, R.color.widget_secundario))
  v.setViewVisibility(R.id.fila2, View.GONE)
  v.setViewVisibility(R.id.punto, View.GONE)
  return v
}

private fun punto(v: RemoteViews, id: Int, color: Int) {
  v.setViewVisibility(id, View.VISIBLE)
  v.setInt(id, "setColorFilter", color)
}

/** Alerta a todo color: fondo naranja o rojo y texto blanco. */
private fun alerta(context: Context, a: Alerta): RemoteViews {
  val v = base(context)
  v.setInt(R.id.raiz, "setBackgroundResource", a.fondo)
  v.setTextViewText(R.id.etiqueta, "PROTECCIÓN CIVIL · ${a.nivel.uppercase()}")
  v.setTextViewText(R.id.titulo, a.titulo)
  v.setTextViewText(R.id.detalle, a.texto)
  v.setTextColor(R.id.etiqueta, Color.argb(217, 255, 255, 255))
  v.setTextColor(R.id.titulo, Color.WHITE)
  v.setTextColor(R.id.detalle, Color.argb(230, 255, 255, 255))
  return v
}

private fun sinDatos(context: Context, etiqueta: String): RemoteViews {
  val v = base(context)
  v.setTextViewText(R.id.etiqueta, etiqueta.uppercase())
  v.setTextViewText(R.id.titulo, "Abre la app")
  v.setTextViewText(R.id.detalle, "Para ver lo de tu colonia")
  return v
}

private fun agua(context: Context, r: Resumen): Triple<String, String, Int> = when (r.aguaEstado) {
  "sin-servicio" -> Triple("Sin agua", r.aguaVuelve?.let { "Vuelve ~$it" } ?: "El municipio ya lo sabe", color(context, R.color.widget_rojo))
  "activo" -> Triple("Con agua", r.aguaHorario, color(context, R.color.widget_verde))
  else -> Triple(if (r.aguaHorario.isEmpty()) "Sin reporte" else "Horario", r.aguaHorario.ifEmpty { "Hoy aún no hay dato" }, color(context, R.color.widget_secundario))
}

private fun basuraDetalle(r: Resumen) = if (r.hora.isEmpty()) "Ruta del municipio" else "~${r.hora} hrs"

abstract class NodexWidget : HomeWidgetProvider() {
  internal abstract fun dibujar(context: Context, r: Resumen?): RemoteViews

  override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
    val vista = dibujar(context, Resumen.de(widgetData))
    for (id in appWidgetIds) appWidgetManager.updateAppWidget(id, vista)
  }
}

/** «Hoy en mi colonia»: la alerta si hay; si no, agua y basura. */
class HoyWidget : NodexWidget() {
  override fun dibujar(context: Context, r: Resumen?): RemoteViews {
    if (r == null) return sinDatos(context, "Hoy en mi colonia")
    r.alerta?.let { return alerta(context, it) }
    val v = base(context)
    val (titulo, detalle, c) = agua(context, r)
    v.setTextViewText(R.id.etiqueta, r.colonia.ifEmpty { "Hoy" }.uppercase())
    v.setTextViewText(R.id.titulo, titulo)
    v.setTextViewText(R.id.detalle, detalle)
    v.setTextViewTextSize(R.id.titulo, TypedValue.COMPLEX_UNIT_SP, 16f)
    punto(v, R.id.punto, c)
    v.setViewVisibility(R.id.fila2, View.VISIBLE)
    v.setTextViewText(R.id.titulo2, "Basura ${(proximaPasada(r.dias) ?: "sin ruta").lowercase()}")
    v.setTextViewText(R.id.detalle2, basuraDetalle(r))
    punto(v, R.id.punto2, color(context, R.color.widget_azul))
    return v
  }
}

/** Basura: qué día pasa el camión. */
class BasuraWidget : NodexWidget() {
  override fun dibujar(context: Context, r: Resumen?): RemoteViews {
    if (r == null) return sinDatos(context, "Basura")
    val v = base(context)
    v.setTextViewText(R.id.etiqueta, "BASURA")
    v.setTextViewText(R.id.titulo, proximaPasada(r.dias) ?: "Sin ruta")
    v.setTextViewTextSize(R.id.titulo, TypedValue.COMPLEX_UNIT_SP, 28f)
    v.setTextViewText(R.id.detalle, listOf(basuraDetalle(r), r.colonia).filter { it.isNotEmpty() }.joinToString(" · "))
    return v
  }
}

/** Protección Civil: la alerta vigente o «Sin alertas». */
class AlertaWidget : NodexWidget() {
  override fun dibujar(context: Context, r: Resumen?): RemoteViews {
    if (r == null) return sinDatos(context, "Protección Civil")
    r.alerta?.let { return alerta(context, it) }
    val v = base(context)
    v.setTextViewText(R.id.etiqueta, "PROTECCIÓN CIVIL")
    v.setTextViewText(R.id.titulo, "Sin alertas")
    v.setTextViewText(R.id.detalle, r.colonia)
    punto(v, R.id.punto, color(context, R.color.widget_verde))
    return v
  }
}
