package com.nb.selfcare.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import com.nb.selfcare.MainActivity
import com.nb.selfcare.R
import com.nb.selfcare.notifications.ReminderActionReceiver
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.text.NumberFormat
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.util.Locale

/** Lo que llevas de agua hoy, con dos vasos a un toque. */
class AguaWidget : WidgetDeCuidado("agua")

/** El ayuno en curso y a qué hora se cumple la meta. */
class AyunoWidget : WidgetDeCuidado("ayuno")

/** Los medicamentos y suplementos de hoy, con su casilla. */
class TomasWidget : WidgetDeCuidado("tomas")

abstract class WidgetDeCuidado(private val cual: String) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        Widgets.pintar(context, manager, cual, ids)

    override fun onAppWidgetOptionsChanged(context: Context, manager: AppWidgetManager, id: Int, opciones: Bundle) =
        Widgets.pintar(context, manager, cual, intArrayOf(id))
}

/** Un botón del widget: se apunta con su hora aunque la app esté cerrada. */
class OrdenDeWidget : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val orden = intent.action ?: return
        if (!orden.startsWith("water:") && !orden.startsWith("dose:")) return
        ReminderActionReceiver.anotar(context, orden)
        Widgets.alAnotar(context)
    }
}

/**
 * Pinta los widgets con lo último que mandó Dart (lib/features/widgets/): los textos llegan en el
 * idioma de la app y los colores son los de su tema. Aquí no se abre la base de datos: lo que se
 * pulsa va a la misma cola que el «Hecho» de los avisos, la app lo aplica al abrirse, y mientras
 * tanto el widget ya lo suma. El día se calcula aquí para que cambie solo a medianoche.
 */
object Widgets {
    private val CLASES = mapOf(
        "agua" to AguaWidget::class.java,
        "ayuno" to AyunoWidget::class.java,
        "tomas" to TomasWidget::class.java,
    )
    private val LAYOUTS = mapOf(
        "agua" to R.layout.widget_agua,
        "ayuno" to R.layout.widget_ayuno,
        "tomas" to R.layout.widget_tomas,
    )
    private val COLORES = mapOf(
        "fondo" to R.color.widget_fondo,
        "alta" to R.color.widget_alta,
        "texto" to R.color.widget_texto,
        "texto2" to R.color.widget_texto2,
        "acento" to R.color.widget_acento,
        "tinta" to R.color.widget_tinta,
    )

    /** El canal con Dart mientras la app está viva; se le avisa de lo pulsado para que lo aplique ya. */
    var canal: MethodChannel? = null

    private fun prefs(c: Context): SharedPreferences = c.getSharedPreferences("nb_widgets", Context.MODE_PRIVATE)

    /** Guarda lo que enseña [cual] (`agua`, `ayuno`, `tomas` o `tema`, en JSON) y lo repinta. */
    fun publicar(c: Context, cual: String, json: String) {
        if (cual != "tema" && cual !in CLASES) return
        prefs(c).edit().putString(cual, json).apply()
        if (cual == "tema") repintarTodo(c) else repintar(c, cual)
    }

    /** Tras apuntar algo (aquí o en un aviso): se ve ya, y la app lo aplica si está abierta. */
    fun alAnotar(c: Context) {
        repintar(c, "agua")
        repintar(c, "tomas")
        canal?.invokeMethod("orden", null)
    }

    fun repintarTodo(c: Context) = CLASES.keys.forEach { repintar(c, it) }

    /** Pide al sistema añadir el widget; `false` si la pantalla de inicio no lo permite. */
    fun fijar(c: Context, cual: String): Boolean {
        val clase = CLASES[cual] ?: return false
        val manager = AppWidgetManager.getInstance(c) ?: return false
        return manager.isRequestPinAppWidgetSupported &&
            manager.requestPinAppWidget(ComponentName(c, clase), null, null)
    }

    private fun repintar(c: Context, cual: String) {
        val manager = AppWidgetManager.getInstance(c) ?: return
        val ids = manager.getAppWidgetIds(ComponentName(c, CLASES.getValue(cual)))
        if (ids.isNotEmpty()) pintar(c, manager, cual, ids)
    }

    private fun leer(c: Context, cual: String): JSONObject? =
        prefs(c).getString(cual, null)?.let { runCatching { JSONObject(it) }.getOrNull() }

    fun pintar(c: Context, manager: AppWidgetManager, cual: String, ids: IntArray) {
        val tema = leer(c, "tema")
        val color = COLORES.mapValues { (k, r) -> tema?.optLong(k, -1L)?.takeIf { it >= 0 }?.toInt() ?: c.getColor(r) }
        val d = leer(c, cual)
        for (id in ids) {
            val v = RemoteViews(c.packageName, LAYOUTS.getValue(cual))
            val t = Lienzo(c, v, color, tamanoDp(c, manager, id))
            t.tinte(R.id.w_fondo, "fondo")
            t.tinte(R.id.w_icono, "acento")
            v.setTextColor(R.id.w_titulo, color.getValue("texto2"))
            d?.optString("titulo")?.takeIf { it.isNotEmpty() }?.let { v.setTextViewText(R.id.w_titulo, it) }
            v.setTextColor(R.id.w_linea, color.getValue(if (cual == "tomas") "texto" else "texto2"))
            when (cual) {
                "agua" -> agua(t, d)
                "ayuno" -> ayuno(t, d)
                else -> tomas(t, d)
            }
            manager.updateAppWidget(id, v)
        }
    }

    private class Lienzo(val c: Context, val v: RemoteViews, val color: Map<String, Int>, val tamano: Pair<Float, Float>) {
        val letra: Float = c.resources.configuration.fontScale

        /** Alto que queda para el contenido, sin los bordes. */
        val alto: Float = tamano.second - 28

        fun tinte(vista: Int, k: String, alfa: Int = 255) {
            v.setInt(vista, "setColorFilter", color.getValue(k))
            v.setInt(vista, "setImageAlpha", alfa)
        }

        fun ver(vista: Int, si: Boolean) = v.setViewVisibility(vista, if (si) View.VISIBLE else View.GONE)

        /** La cifra crece con el widget hasta 38 sp, sin cortarse: [letras] es lo que ocupa. */
        fun cifra(vista: Int, letras: Int, chica: Float, altoComodo: Float) {
            if (alto < altoComodo * letra) return
            val sp = ((tamano.first - 28) / (letras * 0.58f) / letra).coerceIn(chica, 38f)
            v.setTextViewTextSize(vista, TypedValue.COMPLEX_UNIT_SP, sp)
        }

        fun avance(parte: Double) {
            tinte(R.id.w_pista, "alta")
            tinte(R.id.w_avance, "acento")
            v.setInt(R.id.w_avance, "setImageLevel", (parte.coerceIn(0.0, 1.0) * 10000).toInt())
        }
    }

    private fun agua(t: Lienzo, d: JSONObject?) {
        val v = t.v
        for ((boton, fondo, texto, ml) in listOf(
            Boton(R.id.w_a, R.id.w_a_fondo, R.id.w_a_texto, 250),
            Boton(R.id.w_b, R.id.w_b_fondo, R.id.w_b_texto, 500),
        )) {
            t.tinte(fondo, "acento")
            v.setTextColor(texto, t.color.getValue("tinta"))
            v.setOnClickPendingIntent(boton, if (d == null) abrir(t.c, "comida", 30) else mandar(t.c, "water:$ml"))
        }
        v.setTextColor(R.id.w_cifra, t.color.getValue("texto"))
        v.setOnClickPendingIntent(R.id.w_raiz, abrir(t.c, "comida", 30))
        // Lo primero que sobra en un widget bajo es el rótulo; los botones, lo último.
        val cifra = 33 * t.letra
        val linea = 17 * t.letra
        t.ver(R.id.w_linea, t.alto >= 48 + cifra + linea)
        t.ver(R.id.w_barra, t.alto >= 62 + cifra + linea)
        t.ver(R.id.w_cabecera, t.alto >= 62 + cifra + 2 * linea)
        if (d == null) {
            t.avance(0.5)
            return
        }
        val hoy = LocalDate.now().toString()
        val ml = (if (d.optString("dia") == hoy) d.optInt("ml") else 0) + aguaPendiente(t.c, hoy)
        val meta = d.optInt("meta")
        val n = NumberFormat.getIntegerInstance(Locale.forLanguageTag(d.optString("idioma", "es")))
        val total = "${n.format(ml)} ml"
        v.setTextViewText(R.id.w_cifra, total)
        t.cifra(R.id.w_cifra, total.length, 24f, 170f)
        v.setTextViewText(
            R.id.w_linea,
            if (meta in 1..ml) d.optString("hecho") else d.optString("de").replace("{n}", n.format(meta)),
        )
        t.avance(if (meta > 0) ml.toDouble() / meta else 0.0)
    }

    private data class Boton(val vista: Int, val fondo: Int, val texto: Int, val ml: Int)

    private fun ayuno(t: Lienzo, d: JSONObject?) {
        val v = t.v
        v.setOnClickPendingIntent(R.id.w_raiz, abrir(t.c, "ayuno", 31))
        v.setTextColor(R.id.w_crono, t.color.getValue("texto"))
        val inicio = d?.optLong("inicio") ?: 0L
        val activo = inicio > 0
        t.ver(R.id.w_crono, activo)
        t.ver(R.id.w_barra, activo && t.alto >= 14 + 88 * t.letra)
        t.ver(R.id.w_cabecera, !activo || t.alto >= 72 * t.letra)
        t.ver(R.id.w_linea, !activo || t.alto >= 53 * t.letra)
        if (d == null) return
        if (!activo) {
            v.setTextViewText(R.id.w_linea, d.optString("sin"))
            return
        }
        val pasado = (System.currentTimeMillis() - inicio).coerceAtLeast(0)
        val meta = d.optInt("horas") * 3_600_000L
        t.cifra(R.id.w_crono, 8, 26f, 130f)
        v.setChronometer(R.id.w_crono, SystemClock.elapsedRealtime() - pasado, null, true)
        v.setTextViewText(R.id.w_linea, if (meta in 1..pasado) d.optString("hecho") else d.optString("meta"))
        t.avance(if (meta > 0) pasado.toDouble() / meta else 0.0)
    }

    private data class Toma(val clave: String, val nombre: String, val detalle: String, val hora: Int, val hecha: Boolean)

    private fun tomas(t: Lienzo, d: JSONObject?) {
        val v = t.v
        v.setOnClickPendingIntent(R.id.w_raiz, abrir(t.c, "cuidado", 32))
        v.removeAllViews(R.id.w_filas)
        val lista = if (d == null) emptyList() else tomasDeHoy(t.c, d)
        val porTomar = lista.filter { !it.hecha }
        // La cabecera ocupa un renglón; cada fila, 44. Primero lo que falta y luego lo hecho.
        val caben = ((t.alto - 20 * t.letra) / 44).toInt().coerceIn(1, 8)
        val visibles = (porTomar + lista.filter { it.hecha }).take(caben)
        t.ver(R.id.w_filas, visibles.isNotEmpty())
        t.ver(R.id.w_linea, visibles.isEmpty())
        if (d == null) return
        if (visibles.isEmpty()) v.setTextViewText(R.id.w_linea, d.optString(if (d.optJSONArray("programa")?.length() == 0) "vacio" else "nada"))
        v.setTextViewText(
            R.id.w_titulo,
            if (lista.isEmpty()) d.optString("titulo") else "${d.optString("titulo")} · ${lista.size - porTomar.size}/${lista.size}",
        )
        visibles.forEachIndexed { i, toma ->
            val f = RemoteViews(t.c.packageName, R.layout.widget_toma)
            f.setTextViewText(R.id.t_nombre, toma.nombre)
            f.setTextViewText(R.id.t_detalle, toma.detalle)
            f.setTextColor(R.id.t_nombre, t.color.getValue(if (toma.hecha) "texto2" else "texto"))
            f.setTextColor(R.id.t_detalle, t.color.getValue("texto2"))
            // Con la letra muy grande solo cabe el nombre.
            f.setViewVisibility(R.id.t_detalle, if (t.letra > 1.25f) View.GONE else View.VISIBLE)
            f.setImageViewResource(R.id.t_aro, if (toma.hecha) R.drawable.widget_forma_circulo else R.drawable.widget_forma_aro)
            f.setInt(R.id.t_aro, "setColorFilter", t.color.getValue("acento"))
            f.setInt(R.id.t_visto, "setColorFilter", t.color.getValue("tinta"))
            f.setViewVisibility(R.id.t_visto, if (toma.hecha) View.VISIBLE else View.GONE)
            f.setContentDescription(
                R.id.t_boton,
                d.optString(if (toma.hecha) "tomada" else "tomar").replace("{n}", toma.nombre),
            )
            f.setOnClickPendingIntent(
                R.id.t_boton,
                if (toma.hecha) abrir(t.c, "cuidado", 32) else mandar(t.c, toma.clave),
            )
            // Con identificador propio, Android 12+ no recicla la fila equivocada al repintar.
            if (Build.VERSION.SDK_INT >= 31) v.addStableView(R.id.w_filas, f, i) else v.addView(R.id.w_filas, f)
        }
    }

    /** Las tomas de hoy, con las mismas reglas que `TreatmentSchedule.slotsFor`. */
    private fun tomasDeHoy(c: Context, d: JSONObject): List<Toma> {
        val hoy = LocalDate.now()
        val hechas = HashSet<String>()
        if (d.optString("dia") == hoy.toString()) {
            d.optJSONArray("resueltas")?.let { a -> for (i in 0 until a.length()) hechas.add(a.getString(i)) }
        }
        for ((clave, dia) in pendientes(c)) if (dia == hoy.toString()) hechas.add(clave)
        val programa = d.optJSONArray("programa") ?: return emptyList()
        val bit = 1 shl (hoy.dayOfWeek.value - 1)
        val salida = ArrayList<Toma>()
        for (i in 0 until programa.length()) {
            val p = programa.getJSONObject(i)
            if (p.optInt("dias") and bit == 0) continue
            val horas = p.optJSONArray("horas")
            val dosis = p.optString("dosis")
            fun poner(hora: Int?) {
                val clave = "dose:${p.optInt("id")}:${hora ?: "-"}"
                val cuando = if (hora == null) d.optString("cuando") else String.format(Locale.ROOT, "%02d:%02d", hora / 60, hora % 60)
                salida.add(
                    Toma(clave, p.optString("nombre"), if (dosis.isEmpty()) cuando else "$cuando · $dosis", hora ?: 1440, clave in hechas),
                )
            }
            if (horas == null || horas.length() == 0) poner(null) else for (j in 0 until horas.length()) poner(horas.getInt(j))
        }
        return salida.sortedBy { it.hora }
    }

    /** Lo pulsado que la app aún no aplicó: clave y día. */
    private fun pendientes(c: Context): List<Pair<String, String>> = ReminderActionReceiver.pendientes(c).map { (clave, ms) ->
        clave to Instant.ofEpochMilli(ms).atZone(ZoneId.systemDefault()).toLocalDate().toString()
    }

    private fun aguaPendiente(c: Context, hoy: String): Int = pendientes(c)
        .filter { (clave, dia) -> dia == hoy && clave.startsWith("water:") }
        .sumOf { (clave, _) -> clave.removePrefix("water:").toIntOrNull() ?: 0 }

    private const val FIJO = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE

    private fun abrir(c: Context, seccion: String, codigo: Int): PendingIntent = PendingIntent.getActivity(
        c,
        codigo,
        Intent(Intent.ACTION_VIEW, Uri.parse("nb-selfcare://$seccion"), c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
        FIJO,
    )

    private fun mandar(c: Context, orden: String): PendingIntent =
        PendingIntent.getBroadcast(c, 0, Intent(c, OrdenDeWidget::class.java).setAction(orden), FIJO)

    /** En vertical, ancho mínimo y alto máximo; girado, al revés. */
    private fun tamanoDp(c: Context, manager: AppWidgetManager, id: Int): Pair<Float, Float> {
        val o = manager.getAppWidgetOptions(id)
        val girado = c.resources.configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
        val ancho = o.getInt(if (girado) AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH else AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val alto = o.getInt(if (girado) AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT else AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return if (ancho > 0 && alto > 0) Pair(ancho.toFloat(), alto.toFloat()) else Pair(150f, 150f)
    }
}
