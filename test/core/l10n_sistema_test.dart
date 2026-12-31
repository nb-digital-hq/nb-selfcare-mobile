import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/l10n/idioma.dart';

void main() {
  testWidgets('con «Idioma del teléfono» la app cambia al cambiar el teléfono', (t) async {
    addTearDown(t.platformDispatcher.clearLocaleTestValue);
    addTearDown(t.platformDispatcher.clearLocalesTestValue);
    void telefono(String l) {
      t.platformDispatcher.localeTestValue = Locale(l);
      t.platformDispatcher.localesTestValue = <Locale>[Locale(l)];
    }

    telefono('es');
    final AppDatabase db = AppDatabase(NativeDatabase.memory());
    final ProviderContainer c = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    c.listen(localeActivoProvider, (_, _) {});
    expect(c.read(localeActivoProvider).languageCode, 'es');

    telefono('pt');
    await t.pump();
    expect(c.read(localeActivoProvider).languageCode, 'pt');

    await t.runAsync(() => c.read(idiomaControllerProvider.notifier).elegir(Idioma.en));
    telefono('es');
    await t.pump();
    expect(c.read(localeActivoProvider).languageCode, 'en');

    c.dispose();
    await t.runAsync(db.close);
  });
}
