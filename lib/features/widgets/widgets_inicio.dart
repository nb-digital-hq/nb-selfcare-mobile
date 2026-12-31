import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/app_sync_coordinator.dart';
import '../../core/database/app_database.dart';
import '../../core/database/daos/hydration_dao.dart';
import '../../core/l10n/idioma.dart';
import '../../core/l10n/l10n.dart';
import '../../core/platform/native_call.dart';
import '../../shared/theme/sc_colors.dart';
import '../../shared/theme/sc_theme.dart';
import '../../shared/theme/theme_controller.dart';
import '../../shared/utils/current_date_provider.dart';
import '../care/application/care_queries.dart';
import '../care/domain/treatment_schedule.dart';
import '../fasting/application/fasting_queries.dart';
import '../profile_goals/application/profile_queries.dart';

/// Los widgets de la pantalla de inicio de Android: agua, ayuno y tomas de hoy.
///
/// Aquí se decide qué dicen, ya traducido y con el tema activo; Android solo lo pinta
/// (`android/.../widget/Widgets.kt`). Cada uno viaja como texto JSON, así que solo se manda
/// cuando algo cambia de verdad. Lo que se pulsa con la app cerrada espera en la cola de
/// «Hecho» de los avisos y lo aplica [AppSyncCoordinator].
enum WidgetDeInicio { agua, ayuno, tomas }

final StreamProvider<int> _aguaDeHoy = StreamProvider<int>(
  (Ref ref) => ref.watch(hydrationDaoProvider).watchTotalWaterMl(ref.watch(currentDateKeyProvider)),
);

/// Lo que enseña cada widget, o `null` mientras se lee la base: mejor lo de antes que un
/// «0 ml» de un instante.
final datosDeWidgetProvider = Provider.family<String?, WidgetDeInicio>((
  Ref ref,
  WidgetDeInicio cual,
) {
  final AppLocalizations l = ref.watch(l10nProvider);
  switch (cual) {
    case WidgetDeInicio.agua:
      final UserProfile? perfil = ref.watch(userProfileStreamProvider).value;
      final int? ml = ref.watch(_aguaDeHoy).value;
      if (perfil == null || ml == null) return null;
      return jsonEncode(<String, Object?>{
        'titulo': l.widgetAgua,
        'dia': ref.watch(currentDateKeyProvider),
        'ml': ml,
        'meta': perfil.dailyWaterGoalMl,
        'idioma': l.localeName,
        'de': l.widgetAguaDe('{n}'),
        'hecho': l.widgetAguaHecho,
      });
    case WidgetDeInicio.ayuno:
      final AsyncValue<FastingSession?> sesion = ref.watch(activeFastingSessionStreamProvider);
      if (!sesion.hasValue) return null;
      final FastingSession? s = sesion.value;
      final DateTime? fin = s?.startedAt.add(Duration(hours: s.targetHours));
      return jsonEncode(<String, Object?>{
        'titulo': l.widgetAyuno,
        'inicio': s?.startedAt.millisecondsSinceEpoch ?? 0,
        'horas': s?.targetHours ?? 0,
        'meta': s == null
            ? ''
            : l.widgetAyunoMeta(
                '${s.targetHours}',
                '${fin!.hour.toString().padLeft(2, '0')}:${fin.minute.toString().padLeft(2, '0')}',
              ),
        'hecho': s == null ? '' : l.widgetAyunoHecho('${s.targetHours}'),
        'sin': l.widgetAyunoSin,
      });
    case WidgetDeInicio.tomas:
      final String dia = ref.watch(currentDateKeyProvider);
      final List<SupplementsTrackerData>? todos = ref.watch(treatmentsProvider).value;
      final List<SupplementLog>? hechas = ref.watch(doseLogsProvider(dia)).value;
      if (todos == null || hechas == null) return null;
      return jsonEncode(<String, Object?>{
        'titulo': l.widgetTomas,
        'dia': dia,
        // Omitir también resuelve la toma: es una decisión, no algo pendiente.
        'resueltas': <String>[
          for (final SupplementLog g in hechas) 'dose:${g.supplementId}:${g.slotMinutes ?? '-'}',
        ],
        'programa': <Object?>[
          for (final SupplementsTrackerData t in todos)
            if (t.isEnabled)
              <String, Object?>{
                'id': t.id,
                'nombre': t.name,
                'dosis': t.dosage,
                'dias': t.daysOfWeekBitmask,
                'horas': TreatmentSchedule.decodeTimes(t.scheduleJson),
              },
        ],
        'cuando': l.careDoseAnytime,
        'nada': l.careDosesNoneToday,
        'vacio': l.widgetTomasVacio,
        'tomar': l.widgetTomasMarcar('{n}'),
        'tomada': l.widgetTomasHecha('{n}'),
      });
  }
});

String _tema(ScColors c) => jsonEncode(<String, int>{
  'fondo': c.bg2.toARGB32(),
  'alta': c.line2.toARGB32(),
  'texto': c.text.toARGB32(),
  'texto2': c.text2.toARGB32(),
  // En papel no hay acento: tinta sobre papel.
  'acento': (c.isFlat ? c.text : c.accent).toARGB32(),
  'tinta': (c.isFlat ? c.bg : c.ink).toARGB32(),
});

/// Une los widgets con la app mientras esta vive.
class WidgetsDeInicio {
  WidgetsDeInicio(this._ref);

  static const MethodChannel _canal = MethodChannel('com.nb.selfcare/widgets');

  final Ref _ref;

  void iniciar() {
    _canal.setMethodCallHandler((MethodCall m) async {
      if (m.method == 'orden') await _ref.read(appSyncCoordinatorProvider).aplicarPulsado();
    });
    _ref.onDispose(() => _canal.setMethodCallHandler(null));
    for (final WidgetDeInicio w in WidgetDeInicio.values) {
      _ref.listen(datosDeWidgetProvider(w), (_, String? d) {
        if (d != null) _publicar(w.name, d);
      }, fireImmediately: true);
    }
    _ref.listen(
      themeControllerProvider,
      (_, String t) => _publicar('tema', _tema(scThemeByKey(t).colors)),
      fireImmediately: true,
    );
  }

  void _publicar(String cual, String datos) => unawaited(
    callNative<void>(_canal, 'publicar', <String, String>{'cual': cual, 'datos': datos}),
  );

  /// Pide al sistema añadirlo; `false` si la pantalla de inicio no lo permite.
  Future<bool> fijar(WidgetDeInicio w) async =>
      await callNative<bool>(_canal, 'fijar', w.name) ?? false;
}

final Provider<WidgetsDeInicio> widgetsDeInicioProvider = Provider<WidgetsDeInicio>(
  WidgetsDeInicio.new,
);
