import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/clock/clock.dart';
import 'core/database/app_database.dart';
import 'core/database/daos/user_profile_dao.dart';
import 'core/l10n/idioma.dart';
import 'core/navegacion/persistencia.dart';
import 'features/profile_goals/application/demo_seeder.dart';
import 'features/profile_goals/application/enlace_pc.dart';
import 'features/widgets/widgets_inicio.dart';
import 'shared/theme/sc_estilo.dart';
import 'shared/theme/theme_controller.dart';

/// Con `--dart-define=NB_DEMO=true` la app arranca con el perfil ficticio de
/// la documentación (solo si la base aún no tiene perfil).
const bool _demo = bool.fromEnvironment('NB_DEMO');

/// Tema, lenguaje e idioma guardados. Si la base no se deja leer se abre como
/// de fábrica: la pantalla de carga nunca espera por esto.
Future<(String?, String?, String?)> _apariencia(AppDatabase db) async {
  try {
    final UserProfile? perfil = await UserProfileDao(db).getProfile();
    return (
      perfil?.themeMode,
      await db.readUiPreference(kLenguajePrefKey),
      await db.readUiPreference(kIdiomaPrefKey),
    );
  } on Object {
    return (null, null, null);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_demo) {
    final AppDatabase db = AppDatabase();
    await sembrarDemo(
      db,
      ahora: const Clock().now(),
      idioma: localeDe(Idioma.sistema).languageCode,
    );
    await db.close();
  }
  final AppDatabase db = AppDatabase();
  // La última pestaña, los desplazamientos y la apariencia se leen antes de
  // pintar: la app abre ya con su tema, su lenguaje y su idioma.
  await MemoriaDeNavegacion.cargar(db);
  final (String? tema, String? lenguaje, String? idioma) = await _apariencia(db);
  final ProviderContainer contenedor = ProviderContainer(
    overrides: [
      appDatabaseProvider.overrideWith((Ref ref) {
        ref.onDispose(db.close);
        return db;
      }),
      temaInicialProvider.overrideWithValue(tema),
      lenguajeInicialProvider.overrideWithValue(ScLenguaje.desde(lenguaje)),
      idiomaInicialProvider.overrideWithValue(idiomaDeClave(idioma)),
    ],
  );
  // La sincronización con el ordenador vinculado vive fuera del árbol de widgets:
  // solo actúa si la persona vinculó un equipo, y nunca en segundo plano.
  contenedor.read(sincronizacionAutomaticaProvider);
  contenedor.read(widgetsDeInicioProvider).iniciar();
  runApp(UncontrolledProviderScope(container: contenedor, child: const NbSelfcareApp()));
}
