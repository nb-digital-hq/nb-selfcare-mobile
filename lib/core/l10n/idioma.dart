import 'dart:async';

import 'package:flutter/widgets.dart'
    show Locale, WidgetsBinding, WidgetsBindingObserver, WidgetsFlutterBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../database/app_database.dart';
import '../database/seeder/database_seeder.dart';
import 'generated/app_localizations.dart';

/// Idiomas de la interfaz. [sistema] sigue la configuración del teléfono; lo
/// que no sea inglés ni portugués cae en español, el idioma fuente.
enum Idioma { sistema, es, en, pt }

/// Clave de la preferencia en `ui_preferences`.
const String kIdiomaPrefKey = 'idioma';

/// Idioma efectivo de [preferido] (nunca [Idioma.sistema]).
Locale localeDe(Idioma preferido, {Locale? delSistema}) {
  final Idioma efectivo = preferido == Idioma.sistema
      ? switch ((delSistema ?? _localeDelSistema()).languageCode) {
          'en' => Idioma.en,
          'pt' => Idioma.pt,
          _ => Idioma.es,
        }
      : preferido;
  return Locale(efectivo == Idioma.sistema ? 'es' : efectivo.name);
}

/// Locale del sistema a través del binding, para que las pruebas puedan fijarlo.
Locale _localeDelSistema() => WidgetsFlutterBinding.ensureInitialized().platformDispatcher.locale;

/// El idioma del teléfono, también si cambia con la app abierta.
class LocaleDelSistema extends Notifier<Locale> with WidgetsBindingObserver {
  @override
  Locale build() {
    final WidgetsBinding binding = WidgetsFlutterBinding.ensureInitialized()..addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    return _localeDelSistema();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => state = _localeDelSistema();
}

final NotifierProvider<LocaleDelSistema, Locale> localeDelSistemaProvider =
    NotifierProvider<LocaleDelSistema, Locale>(LocaleDelSistema.new);

Idioma idiomaDeClave(String? clave) =>
    Idioma.values.firstWhere((Idioma i) => i.name == clave, orElse: () => Idioma.sistema);

/// Idioma guardado, leído en `main()` antes del primer fotograma.
final Provider<Idioma> idiomaInicialProvider = Provider<Idioma>((Ref ref) => Idioma.sistema);

/// Preferencia de idioma, persistida. Al cambiar fija también el formato de
/// cifras y fechas de `intl` ("82,5" en español y portugués, "82.5" en inglés).
class IdiomaController extends Notifier<Idioma> {
  @override
  Idioma build() {
    unawaited(_hidratar());
    ref.listen(localeDelSistemaProvider, (Locale? antes, Locale ahora) {
      if (state != Idioma.sistema || antes?.languageCode == ahora.languageCode) return;
      _aplicar(state);
      unawaited(_retraducir());
    });
    final Idioma inicial = ref.read(idiomaInicialProvider);
    _aplicar(inicial);
    return inicial;
  }

  Future<void> _hidratar() async {
    try {
      final String? guardado = await ref.read(appDatabaseProvider).readUiPreference(kIdiomaPrefKey);
      final Idioma idioma = idiomaDeClave(guardado);
      if (idioma != state) {
        _aplicar(idioma);
        state = idioma;
      }
      // Los alimentos de partida siguen al idioma de la interfaz.
      await _retraducir();
    } on Object {
      // Sin base de datos (pruebas o cierre) se queda el idioma del sistema.
    }
  }

  Future<void> _retraducir() async {
    try {
      await DatabaseSeeder.retraducirSemilla(
        ref.read(appDatabaseProvider),
        localeDe(state).languageCode,
      );
    } on Object {
      // Se reintenta en la próxima apertura.
    }
  }

  Future<void> elegir(Idioma idioma) async {
    _aplicar(idioma);
    state = idioma;
    final AppDatabase db = ref.read(appDatabaseProvider);
    await db.writeUiPreference(kIdiomaPrefKey, idioma.name);
    // También con «Sistema»: se resuelve al idioma real que muestra la interfaz.
    await DatabaseSeeder.retraducirSemilla(db, localeDe(idioma).languageCode);
  }

  void _aplicar(Idioma idioma) => Intl.defaultLocale = localeDe(idioma).languageCode;
}

final NotifierProvider<IdiomaController, Idioma> idiomaControllerProvider =
    NotifierProvider<IdiomaController, Idioma>(IdiomaController.new);

/// Locale efectivo de la interfaz.
final Provider<Locale> localeActivoProvider = Provider<Locale>(
  (Ref ref) => localeDe(
    ref.watch(idiomaControllerProvider),
    delSistema: ref.watch(localeDelSistemaProvider),
  ),
);

/// Textos en el idioma activo para servicios sin `BuildContext` (avisos,
/// informe en PDF, consejos de ayuno).
final Provider<AppLocalizations> l10nProvider = Provider<AppLocalizations>(
  (Ref ref) => lookupAppLocalizations(ref.watch(localeActivoProvider)),
);
