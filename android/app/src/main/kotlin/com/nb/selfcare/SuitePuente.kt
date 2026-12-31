package com.nb.selfcare

import android.content.ContentProvider
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import android.net.Uri
import android.os.Bundle
import android.os.ParcelFileDescriptor
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * Puente local con NB Hub Mobile (contrato de integración de la suite 1.1).
 *
 * Solo lo abre una app firmada con la misma llave que NB SelfCare Mobile (permiso
 * `signature`). No abre red: NB Hub Mobile lleva estos datos al PC por NB Mesh.
 * Nunca entrega tratamientos, síntomas, diario ni medidas del cuerpo.
 *
 * Métodos de `ContentResolver.call`:
 * - `contrato`: versión del contrato, módulos, ámbitos y acciones.
 * - `tablero`: la instantánea `nb.selfcare` (metas del día, anillo, hábitos, copia).
 * - `destino`: siempre `local`; NB SelfCare no tiene sesión multimedia que mande al PC.
 * - `orden`: `abrir` (extra `ruta`, p. ej. `comida`, o un enlace `nb-selfcare://…`) y
 *   `buscar` (abre Comer). Lo no anunciado se rechaza.
 * - `consulta`: Spotlight sobre alimentos y recetas locales.
 * - `copias`: copias automáticas; `openFile` de `copias/<nombre>` en solo lectura.
 */
class SuitePuente : ContentProvider() {
    // openFile también exige el permiso de firma (ver `call`).

    override fun onCreate(): Boolean = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle {
        val c = context ?: return error("SUITE_NO_CONTEXT")
        // Android no aplica `android:permission` del manifiesto a `ContentResolver.call`:
        // el permiso de firma se comprueba aquí, antes de cualquier método.
        rechazo(c.checkCallingOrSelfPermission(PERMISO))?.let { return error(it) }
        return when (method) {
            "contrato" -> ok(prefs(c).getString(CLAVE_CONTRATO, null) ?: contratoMinimo())
            "tablero" -> prefs(c).getString(CLAVE_TABLERO, null)?.let { ok(it) } ?: error("SUITE_NOT_READY")
            "destino" -> ok(JSONObject().put("destino", "local").toString())
            "orden" -> orden(c, arg ?: "", extras)
            "consulta" -> consulta(c, arg ?: "", extras?.getInt("limite", 20) ?: 20)
            "copias" -> ok(listarCopias(c).toString())
            else -> error("SUITE_UNKNOWN_METHOD")
        }
    }

    private fun orden(c: Context, accion: String, extras: Bundle?): Bundle {
        if (accion !in ACCIONES) return error("SUITE_ACTION_NOT_ANNOUNCED")
        val seccion = when (accion) {
            "abrir" -> seccionSegura(extras?.getString("ruta")) ?: "hoy"
            else -> "comida"
        }
        val i = Intent(Intent.ACTION_VIEW, Uri.parse("nb-selfcare://$seccion"), c, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        c.startActivity(i)
        return ok("{}")
    }

    /** Acepta `seccion`, `seccion?…` o `nb-selfcare://seccion?…`; el enrutador valida el resto. */
    internal fun seccionSegura(ruta: String?): String? {
        val r = ruta?.removePrefix("nb-selfcare://")?.substringBefore('?')?.substringBefore('/') ?: return null
        return r.takeIf { Regex("^[a-z]{1,20}$").matches(it) }
    }

    private fun consulta(c: Context, texto: String, limite: Int): Bundle {
        val t = texto.trim().take(80)
        val lim = limite.coerceIn(1, 50)
        val salida = JSONArray()
        if (t.isEmpty()) return ok(salida.toString())
        val base = File(c.filesDir.parentFile, "app_flutter/nb_selfcare.sqlite")
        if (!base.exists()) return ok(salida.toString())
        val patron = "%" + t.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        runCatching {
            SQLiteDatabase.openDatabase(base.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
                for ((tabla, tipo, seccion) in listOf(
                    Triple("food_items", "alimento", "comida"),
                    Triple("recipes", "receta", "cocina"),
                )) {
                    db.rawQuery(
                        "SELECT id, name FROM $tabla WHERE name LIKE ? ESCAPE '\\' " +
                            "ORDER BY (name LIKE ? ESCAPE '\\') DESC, name LIMIT ?",
                        arrayOf(patron, "$t%", lim.toString()),
                    ).use { cur ->
                        while (cur.moveToNext()) {
                            val titulo = cur.getString(1) ?: continue
                            val puntuacion = when {
                                titulo.equals(t, ignoreCase = true) -> 1.0
                                titulo.startsWith(t, ignoreCase = true) -> 0.85
                                else -> 0.7
                            }
                            salida.put(
                                JSONObject()
                                    .put("app", "nb.selfcare")
                                    .put("tipo", tipo)
                                    .put("titulo", titulo.take(200))
                                    .put("accion", "nb-selfcare://$seccion/${cur.getLong(0)}")
                                    .put("puntuacion", puntuacion),
                            )
                        }
                    }
                }
            }
        }
        return ok(salida.toString())
    }

    private fun carpetaCopias(c: Context) = File(c.filesDir.parentFile, "app_flutter/copias")

    private fun nombreValido(n: String) = Regex("^nb\\.selfcare-\\d{8}T\\d{6}Z\\.nbexport$").matches(n)

    private fun listarCopias(c: Context): JSONArray {
        val a = JSONArray()
        carpetaCopias(c).listFiles()?.filter { nombreValido(it.name) }?.sortedBy { it.name }?.forEach {
            a.put(JSONObject().put("nombre", it.name).put("bytes", it.length()))
        }
        return a
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        val c = context ?: return null
        if (rechazo(c.checkCallingOrSelfPermission(PERMISO)) != null) throw SecurityException("SUITE_FORBIDDEN")
        if (mode != "r") return null
        val seg = uri.pathSegments
        if (seg.size != 2 || seg[0] != "copias" || !nombreValido(seg[1])) return null
        val f = File(carpetaCopias(c), seg[1])
        if (!f.isFile) return null
        return ParcelFileDescriptor.open(f, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun query(u: Uri, p: Array<out String>?, s: String?, a: Array<out String>?, o: String?): Cursor? = null
    override fun getType(uri: Uri): String? = null
    override fun insert(uri: Uri, values: ContentValues?): Uri? = null
    override fun delete(uri: Uri, s: String?, a: Array<out String>?): Int = 0
    override fun update(uri: Uri, v: ContentValues?, s: String?, a: Array<out String>?): Int = 0

    companion object {
        private const val PREFS = "nb_suite"
        const val CLAVE_TABLERO = "tablero"
        const val CLAVE_CONTRATO = "contrato"
        val ACCIONES = listOf("abrir", "buscar")
        const val PERMISO = "com.nb.selfcare.permission.SUITE"

        /** Código de error si quien llama no tiene el permiso de firma; `null` si puede pasar. */
        fun rechazo(estadoPermiso: Int): String? =
            if (estadoPermiso == PackageManager.PERMISSION_GRANTED) null else "SUITE_FORBIDDEN"

        fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

        /** Lo llama MainActivity cuando Dart publica (`com.nb.selfcare/suite`). */
        fun publicar(c: Context, tablero: String?, contrato: String?) {
            prefs(c).edit().apply {
                tablero?.let { putString(CLAVE_TABLERO, it) }
                contrato?.let { putString(CLAVE_CONTRATO, it) }
            }.apply()
        }

        private fun ok(json: String) = Bundle().apply { putString("json", json) }
        private fun error(codigo: String) = Bundle().apply { putString("error", codigo) }

        private fun contratoMinimo(): String = JSONObject()
            .put("app", "nb.selfcare")
            .put("contrato", "1.1")
            .put("modulos", JSONArray())
            .put("ambitos", JSONArray())
            .put("acciones", JSONArray(ACCIONES))
            .toString()
    }
}
