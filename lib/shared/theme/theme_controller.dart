import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/daos/user_profile_dao.dart';
import 'sc_estilo.dart';
import 'sc_theme.dart';

/// Tema de fábrica: el oscuro oficial de NB SelfCare en el catálogo de la suite.
const String kDefaultThemeKey = 'selfcare_pulso_nocturno';

/// Tema y lenguaje leídos en `main()` antes del primer fotograma, para que la
/// app no se pinte un instante con los de fábrica.
final Provider<String?> temaInicialProvider = Provider<String?>((Ref ref) => null);
final Provider<ScLenguaje> lenguajeInicialProvider = Provider<ScLenguaje>(
  (Ref ref) => ScLenguaje.tonal,
);

/// Clave del lenguaje de diseño en `ui_preferences`.
const String kLenguajePrefKey = 'lenguaje_diseno';

/// Lenguaje de diseño activo: Tonal, Suave o Nítido. Se guarda al elegirlo.
class LenguajeController extends Notifier<ScLenguaje> {
  @override
  ScLenguaje build() => ref.read(lenguajeInicialProvider);

  Future<void> elegir(ScLenguaje l) async {
    state = l;
    await ref.read(appDatabaseProvider).writeUiPreference(kLenguajePrefKey, l.id);
  }

  /// Tras restaurar una copia manda lo que traía guardado.
  Future<void> releer() async => state = ScLenguaje.desde(
    await ref.read(appDatabaseProvider).readUiPreference(kLenguajePrefKey),
  );
}

final NotifierProvider<LenguajeController, ScLenguaje> lenguajeControllerProvider =
    NotifierProvider<LenguajeController, ScLenguaje>(LenguajeController.new);

/// Controlador reactivo del tema visual activo en NB SelfCare.
///
/// Todos los temas del catálogo (incluidos los de aspecto papel) son
/// equivalentes: ninguno depende del hardware del teléfono.
class ThemeController extends Notifier<String> {
  @override
  String build() {
    // Si el perfil ya fue cargado, se usa su tema; de lo contrario el tema por defecto.
    final String? userTheme = ref.watch(_profileThemeKeyProvider).value;

    if (userTheme != null && userTheme.isNotEmpty) {
      // Las claves del catálogo anterior abren con su equivalente de la suite.
      return userTheme == kDynamicThemeKey ? userTheme : migrarTema(userTheme);
    }

    // Antes de que llegue el perfil, el tema leído al arrancar.
    final String? inicial = ref.read(temaInicialProvider);
    if (inicial == null || inicial.isEmpty) return kDefaultThemeKey;
    return inicial == kDynamicThemeKey ? inicial : migrarTema(inicial);
  }

  /// Selecciona un tema por su clave identificadora y lo persiste en la base de datos local.
  Future<void> selectTheme(String key) async {
    state = key;
    final userProfileDao = ref.read(userProfileDaoProvider);
    await userProfileDao.updateThemeMode(key);
  }
}

/// Clave de tema guardada en el perfil (lectura directa: `shared/` no depende de features).
final _profileThemeKeyProvider = StreamProvider<String?>((Ref ref) {
  return ref
      .watch(userProfileDaoProvider)
      .watchProfile()
      .map((UserProfile? profile) => profile?.themeMode)
      .distinct();
});

/// Provider reactivo del tema activo (clave identificadora).
final themeControllerProvider = NotifierProvider<ThemeController, String>(ThemeController.new);

/// Provider de la definición activa del tema.
final activeScThemeDefProvider = Provider<ScThemeDef>((ref) {
  final String key = ref.watch(themeControllerProvider);
  return scThemeByKey(key);
});
