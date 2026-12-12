import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:nb_selfcare/core/sync/campos_sincronizacion.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await initializeDateFormatting('en');
  });

  test('la revisión de cambios no enseña códigos ni fechas crudas', () {
    expect(valorDeCampo('biological_sex', 'male', 'es'), 'Hombre');
    expect(valorDeCampo('biological_sex', 'female', 'en'), 'Female');
    expect(valorDeCampo('active_diet_phase', 'deficit', 'es'), 'Déficit');
    final String nacimiento = valorDeCampo('birth_date', '2006-01-08T00:00:00.000 -05:00', 'es');
    expect(nacimiento, isNot(contains('T00')));
    expect(nacimiento, contains('2006'));
    expect(nacimiento, contains('8'));
  });
}
