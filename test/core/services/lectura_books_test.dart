import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nb_selfcare/core/services/lectura_books.dart';

/// Mismos casos que `interpretar_lectura` en NB SelfCare de escritorio.
String _doc(DateTime cuando, int minutos, int meta) => jsonEncode(<String, Object>{
  'version': 1,
  'app': 'nb.books',
  'actualizado': cuando.millisecondsSinceEpoch ~/ 1000,
  'minutosHoy': minutos,
  'paginasHoy': 0,
  'rachaDias': 4,
  'metaMinutos': meta,
});

void main() {
  final DateTime hoy = DateTime(2026, 12, 24);
  final DateTime deHoy = DateTime(2026, 12, 24, 9, 30);

  test('sin meta, «Leer» se cumple con 10 minutos', () {
    final LecturaHoy l = LecturaBooks.interpretar(_doc(deHoy, 25, 0), hoy)!;
    expect((l.minutosHoy, l.rachaDias, l.objetivo, l.hecho), (25, 4, 10, true));
    expect(LecturaBooks.interpretar(_doc(deHoy, 5, 0), hoy)!.hecho, isFalse);
  });

  test('con meta de NB Books manda su meta', () {
    expect(LecturaBooks.interpretar(_doc(deHoy, 25, 30), hoy)!.hecho, isFalse);
    expect(LecturaBooks.interpretar(_doc(deHoy, 30, 30), hoy)!.hecho, isTrue);
  });

  test('un archivo de ayer cuenta cero minutos hoy y conserva la racha', () {
    final LecturaHoy l = LecturaBooks.interpretar(_doc(DateTime(2026, 12, 23, 22), 40, 0), hoy)!;
    expect((l.minutosHoy, l.rachaDias, l.hecho), (0, 4, false));
  });

  test('se rechaza lo que no es lectura-v1 de NB Books y se acotan los valores', () {
    expect(LecturaBooks.interpretar('{"version":1,"app":"otra","actualizado":0}', hoy), isNull);
    expect(LecturaBooks.interpretar('{"version":2,"app":"nb.books","actualizado":0}', hoy), isNull);
    expect(LecturaBooks.interpretar('{"version":1,"app":"nb.books"}', hoy), isNull);
    expect(LecturaBooks.interpretar('no es json', hoy), isNull);
    expect(LecturaBooks.interpretar(_doc(deHoy, 99999, -3), hoy)!.minutosHoy, 1440);
    expect(LecturaBooks.interpretar(_doc(deHoy, 99999, -3), hoy)!.metaMinutos, 0);
  });
}
