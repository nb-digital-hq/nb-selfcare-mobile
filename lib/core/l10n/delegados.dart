import 'package:material_ui/material_ui.dart';

import 'generated/app_localizations.dart';

/// Delegados de idioma de la app.
///
/// `flutter gen-l10n` sigue poniendo en su lista de delegados los textos de
/// Material del SDK, pero los componentes vienen de `material_ui` y buscan los
/// suyos. Esta lista junta los textos propios con los de `material_ui`; es la
/// que deben usar la app y las pruebas.
const List<LocalizationsDelegate<dynamic>> kDelegadosDeIdioma = <LocalizationsDelegate<dynamic>>[
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];
