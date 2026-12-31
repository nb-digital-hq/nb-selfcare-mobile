import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/clock/clock.dart';
import 'package:nb_selfcare/core/database/app_database.dart';
import 'package:nb_selfcare/core/domain/enums.dart';
import 'package:nb_selfcare/core/l10n/delegados.dart';
import 'package:nb_selfcare/core/l10n/l10n.dart';
import 'package:nb_selfcare/features/body_metrics/application/body_queries.dart';
import 'package:nb_selfcare/features/profile_goals/presentation/widgets/perfil/female_cycle_card.dart';
import 'package:nb_selfcare/shared/theme/sc_theme.dart';
import 'package:nb_selfcare/shared/utils/cycle_phase_calculator.dart';

import '../support/l10n_es.dart';

Future<UserProfile> _perfil() async {
  final AppDatabase db = AppDatabase(NativeDatabase.memory());
  await db
      .into(db.userProfiles)
      .insert(
        UserProfilesCompanion.insert(
          name: 'Persona de prueba',
          birthDate: DateTime(1996, 5, 20),
          biologicalSex: BiologicalSex.female,
          heightCm: 165,
          targetWeightKg: 60,
        ),
      );
  final UserProfile perfil = await db.select(db.userProfiles).getSingle();
  await db.close();
  return perfil;
}

void main() {
  late UserProfile perfil;

  Future<void> mostrar(WidgetTester tester, {required int diaDelCiclo, required int largo}) async {
    final DateTime hoy = DateTime(2026, 11, 20, 9);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(hoy)),
          latestFemaleCycleStreamProvider.overrideWith(
            (ref) => Stream<FemaleCycleLog?>.value(
              FemaleCycleLog(
                id: 1,
                cycleStartDate: DateTime(hoy.year, hoy.month, hoy.day - diaDelCiclo + 1),
                cycleLengthDays: largo,
                symptomsJson: '[]',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: kDelegadosDeIdioma,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: ScTheme.build('salvia_lino'),
          home: Scaffold(
            body: SingleChildScrollView(child: FemaleCycleCard(profile: perfil)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('la fase que se lee es la que ajusta la meta del día', (tester) async {
    perfil = (await tester.runAsync(_perfil))!;
    for (final int largo in <int>[21, 28, 35, 45]) {
      for (int dia = 1; dia <= largo; dia++) {
        await mostrar(tester, diaDelCiclo: dia, largo: largo);
        final CyclePhaseInfo fase = CyclePhaseCalculator.phaseFor(
          cycleStart: DateTime(2026, 11, 20 - dia + 1),
          cycleLengthDays: largo,
          date: DateTime(2026, 11, 20),
        );
        final String nombre = switch (fase.phase) {
          FemaleCyclePhase.menstrual => l10nEs.perfilFaseMenstrual,
          FemaleCyclePhase.follicular => l10nEs.perfilFaseFolicular,
          FemaleCyclePhase.ovulatory => l10nEs.perfilFaseDeOvulacion,
          FemaleCyclePhase.luteal => l10nEs.perfilFaseLuteaPremenstrual,
          FemaleCyclePhase.unknown => '',
        };
        expect(
          find.text(l10nEs.perfilDiaDe(nombre, '$dia', '$largo')),
          findsOneWidget,
          reason: 'día $dia de $largo',
        );
        expect(
          find.text(l10nEs.perfilAjusteMetabolicoActivo150Kcal),
          fase.recommendedCaloricSurgeKcal > 0 ? findsOneWidget : findsNothing,
          reason: 'día $dia de $largo',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
}
