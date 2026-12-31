package com.nb.selfcare

import android.content.pm.PackageManager
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SuitePuenteTest {
    @Test
    fun sinPermisoDeFirmaSeRechaza() {
        assertEquals("SUITE_FORBIDDEN", SuitePuente.rechazo(PackageManager.PERMISSION_DENIED))
        assertEquals("SUITE_FORBIDDEN", SuitePuente.rechazo(-42))
    }

    @Test
    fun conPermisoDeFirmaPasa() {
        assertNull(SuitePuente.rechazo(PackageManager.PERMISSION_GRANTED))
    }

    @Test
    fun soloSeccionesSimples() {
        val p = SuitePuente()
        assertEquals("comida", p.seccionSegura("nb-selfcare://comida?alimento=3"))
        assertEquals("cuidado", p.seccionSegura("cuidado"))
        assertNull(p.seccionSegura("../datos"))
        assertNull(p.seccionSegura(null))
    }
}
