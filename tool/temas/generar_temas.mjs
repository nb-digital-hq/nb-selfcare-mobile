#!/usr/bin/env node
/**
 * Genera `lib/shared/theme/temas_suite.dart` desde el catálogo único de cien temas
 * de la suite (`tool/temas/temas_suite.json`, copia de Estetica Ideas). Orden: los
 * diez de NB SelfCare, el resto de la suite en orden canónico y los personales.
 * Uso: node tool/temas/generar_temas.mjs [--comprobar]
 */
import { execFileSync } from 'node:child_process';
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { resolve } from 'node:path';

const raiz = resolve(import.meta.dirname, '../..');
const destino = resolve(raiz, 'lib/shared/theme/temas_suite.dart');
const { temas } = JSON.parse(readFileSync(resolve(import.meta.dirname, 'temas_suite.json'), 'utf8'));
const orden = ['nb_selfcare', 'nb_hub', 'nb_books', 'nb_sound', 'nb_capital', 'nb_vault', 'nb_memory', 'personal'];
const hex = (c) => `0xFF${c.slice(1).toUpperCase()}`;
const linea = (c) => `0x33${c.slice(1).toUpperCase()}`;
const lista = orden.flatMap((g) => temas.filter((t) => t.grupo === g));
let dart = `// GENERADO por tool/temas/generar_temas.mjs. NO SE EDITA A MANO.
// Catálogo único de la suite NB Digital: ${lista.length} temas.
part of 'sc_theme.dart';

final List<ScThemeDef> kTemasSuite = <ScThemeDef>[
`;
for (const t of lista) {
  const c = t.colores;
  dart += `  _def(
    '${t.id}',
    nombre: '${t.nombre.replace(/'/g, "\\'")}',
    grupo: '${t.grupo}',
    bg: ${hex(c.fondo)},
    bg2: ${hex(c.fondoElevado)},
    bg3: ${hex(c.superficieAlt)},
    line: ${linea(c.borde)},
    line2: ${hex(c.borde)},
    text: ${hex(c.texto)},
    text2: ${hex(c.textoSec)},
    text3: ${hex(c.textoMuted)},
    accent: ${hex(c.acento)},
    accent2: ${hex(c.acentoFuerte)},
    success: ${hex(c.exito)},
    warning: ${hex(c.advertencia)},
    danger: ${hex(c.peligro)},${t.papel ? '\n    isFlat: true,' : ''}${t.id.startsWith('personal_eink') ? '\n    isMonochromeEink: true,' : ''}
  ),
`;
}
dart += '];\n';
// La salida pasa por `dart format`, igual que el resto del código de Dart.
const carpeta = mkdtempSync(join(tmpdir(), 'temas-'));
const temporal = join(carpeta, 'temas_suite.dart');
writeFileSync(temporal, dart);
execFileSync('dart', ['format', temporal], { stdio: 'ignore' });
const formateado = readFileSync(temporal, 'utf8');
rmSync(carpeta, { recursive: true, force: true });
if (process.argv.includes('--comprobar')) {
  if (readFileSync(destino, 'utf8') !== formateado) {
    console.error('temas_suite.dart está desactualizado: node tool/temas/generar_temas.mjs');
    process.exit(1);
  }
  console.log('Temas de la suite: al día.');
} else {
  writeFileSync(destino, formateado);
  console.log(`Temas generados: ${lista.length}`);
}
