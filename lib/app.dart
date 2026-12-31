import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/router/app_router.dart';
import 'core/constants/app_constants.dart';
import 'core/l10n/delegados.dart';
import 'core/l10n/generated/app_localizations.dart';
import 'core/l10n/idioma.dart';
import 'shared/theme/sc_estilo.dart';
import 'shared/theme/sc_theme.dart';
import 'shared/theme/theme_controller.dart';

/// Widget raíz: enrutador, idioma elegido (o el del sistema) y tema activo.
class NbSelfcareApp extends ConsumerWidget {
  const NbSelfcareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String activeThemeKey = ref.watch(themeControllerProvider);
    final ScLenguaje lenguaje = ref.watch(lenguajeControllerProvider);
    final router = ref.watch(appRouterProvider);

    return DynamicColorBuilder(
      // Los esquemas del fondo de pantalla llegan con el tipo de Material del
      // SDK; aquí solo se leen sus colores, que son los mismos `Color`.
      builder: (light, dark) {
        final bool dynamicTheme =
            activeThemeKey == kDynamicThemeKey && light != null && dark != null;
        return MaterialApp.router(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: dynamicTheme
              ? ScTheme.build(
                  activeThemeKey,
                  lenguaje: lenguaje,
                  override: dynamicThemeDef(
                    brightness: light.brightness,
                    primary: light.primary,
                    secondary: light.secondary,
                    onPrimary: light.onPrimary,
                    primaryContainer: light.primaryContainer,
                  ),
                )
              : ScTheme.build(activeThemeKey, lenguaje: lenguaje),
          darkTheme: dynamicTheme
              ? ScTheme.build(
                  activeThemeKey,
                  lenguaje: lenguaje,
                  override: dynamicThemeDef(
                    brightness: dark.brightness,
                    primary: dark.primary,
                    secondary: dark.secondary,
                    onPrimary: dark.onPrimary,
                    primaryContainer: dark.primaryContainer,
                  ),
                )
              : null,
          themeMode: dynamicTheme ? ThemeMode.system : ThemeMode.light,
          // En papel el cambio de tema se dibuja de una vez (un fundido de
          // colores dejaría estelas en la pantalla de tinta).
          themeAnimationDuration: scThemeByKey(activeThemeKey).colors.isFlat
              ? Duration.zero
              : kThemeAnimationDuration,
          locale: ref.watch(localeActivoProvider),
          localizationsDelegates: kDelegadosDeIdioma,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
          // Horas siempre en 24 h, como en el resto de la app ("22:30"). Con el
          // formato de 12 h del sistema, el selector en modo texto rechazaba
          // las horas de la tarde porque no mostraba AM/PM.
          builder: (BuildContext context, Widget? child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
    );
  }
}
