import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/services/suite_service.dart';

void main() {
  test('el nombre de una copia guarda su momento exacto', () {
    final DateTime momento = DateTime.utc(2026, 12, 30, 23, 59, 7);
    expect(SuiteService.fechaDe(SuiteService.nombre(momento)).toUtc(), momento);
  });
}
