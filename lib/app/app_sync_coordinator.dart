import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/database/daos/user_profile_dao.dart';
import '../core/l10n/idioma.dart';
import '../features/acompanante/application/acompanante.dart';
import '../features/care/application/checkup_service.dart';
import '../features/care/application/health_log_services.dart';
import '../features/care/application/treatment_service.dart';
import '../features/fasting/application/fasting_service.dart';
import '../features/nutrition_hydration/application/hydration_service.dart';
import '../features/profile_goals/application/reminder_service.dart';
import '../features/today/application/health_sync_service.dart';
import '../shared/theme/theme_controller.dart';
import '../shared/utils/date_time_extensions.dart';

/// Mantiene alineado lo que vive fuera de la base de datos (notificaciones,
/// alarmas, Health Connect) al abrir o reanudar la app y tras restaurar un respaldo.
class AppSyncCoordinator {
  AppSyncCoordinator(this._ref);

  final Ref _ref;
  bool _running = false;

  Future<void> sync() async {
    if (_running) return;
    _running = true;
    try {
      final UserProfile? profile = await _ref.read(userProfileDaoProvider).getProfile();
      if (profile == null) return;
      await _ref.read(fastingServiceProvider).reconcileTimerNotification();
      await aplicarPulsado();
      // Siembra + tipos nuevos de recordatorio + reprogramación.
      await _ref.read(reminderServiceProvider).seedDefaults();
      await _ref.read(checkupServiceProvider).seedIfEmpty();
      await _ref.read(healthSyncServiceProvider).syncRecentDays();
      await _ref.read(vitalServiceProvider).syncFromHealthConnect();
    } finally {
      _running = false;
    }
  }

  /// Lo pulsado en avisos y widgets, con la hora en que se pulsó.
  Future<void> aplicarPulsado() => _ref
      .read(treatmentServiceProvider)
      .applyNotificationActions(
        agua: (int ml, DateTime at) =>
            _ref.read(hydrationServiceProvider).logGlass(dateKey: at.dateKey, volumeMl: ml, at: at),
      );

  /// Tras restaurar un respaldo el estado externo debe seguir a la base nueva
  /// aunque una sincronización de arranque siga en curso (Health Connect puede
  /// tardar), así que el aviso de ayuno y el idioma se alinean sin pasar por el
  /// candado de [sync].
  Future<void> afterRestore() async {
    _ref.invalidate(idiomaControllerProvider);
    _ref.invalidate(acompananteProvider);
    await _ref.read(lenguajeControllerProvider.notifier).releer();
    await _ref.read(fastingServiceProvider).reconcileTimerNotification();
    await sync();
  }
}

final appSyncCoordinatorProvider = Provider<AppSyncCoordinator>(AppSyncCoordinator.new);
