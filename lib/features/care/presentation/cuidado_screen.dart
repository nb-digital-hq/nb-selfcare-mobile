import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/widgets/profile_button.dart';
import '../../../core/domain/care_enums.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/navegacion/persistencia.dart';
import '../../../shared/theme/sc_colors.dart';
import '../../../shared/theme/sc_estilo.dart';
import '../../../shared/theme/sc_tokens.dart';
import '../../../shared/utils/current_date_provider.dart';
import '../../../shared/widgets/entrance.dart';
import '../../../shared/widgets/top_bar.dart';
import '../../quit/presentation/widgets/quit_card.dart';
import '../application/care_queries.dart';
import 'widgets/checkups_card.dart';
import 'widgets/guided_care_cards.dart';
import 'widgets/habits_card.dart';
import 'widgets/substances_card.dart';
import 'widgets/support_lines.dart';
import 'widgets/symptoms_card.dart';
import 'widgets/treatments_card.dart';
import 'widgets/vitals_card.dart';

/// Pestaña "Cuidado": lo que no es comida, cuerpo ni Nibi pero también es
/// cuidarse. Cada apartado se puede ocultar en Ajustes; los signos vitales solo
/// aparecen si la persona tiene el aparato.
class CuidadoScreen extends ConsumerWidget {
  const CuidadoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AppLocalizations l10n = context.l10n;
    final String dateKey = ref.watch(currentDateKeyProvider);
    final Set<CareModule> modules = ref.watch(careModulesProvider);
    final Set<VitalKind> vitals = ref.watch(vitalDevicesProvider);

    int order = 0;
    Widget enter(Widget child) => Entrance(index: order++, child: child);

    final List<Widget> cards = <Widget>[
      if (modules.contains(CareModule.quit)) const QuitCard(),
      if (modules.contains(CareModule.treatments)) TreatmentsCard(dateKey: dateKey),
      if (modules.contains(CareModule.habits)) HabitsCard(dateKey: dateKey),
      if (modules.contains(CareModule.pelvicFloor)) const PelvicFloorCard(),
      if (modules.contains(CareModule.activeBreaks)) const ActiveBreaksCard(),
      if (vitals.isNotEmpty) VitalsCard(kinds: vitals),
      if (modules.contains(CareModule.symptoms)) SymptomsCard(dateKey: dateKey),
      if (modules.contains(CareModule.checkups)) const CheckupsCard(),
      if (modules.contains(CareModule.substances)) const SubstancesCard(),
    ];

    return Scaffold(
      backgroundColor: context.estilo.fondoRaiz(c),
      body: SafeArea(
        bottom: false,
        child: ScrollPersistido(
          clave: 'cuidado',
          builder: (BuildContext context, ScrollController controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.only(bottom: ScSpace.bottomInset),
            children: <Widget>[
              TopBar(title: l10n.careTitle, large: true, leading: const ProfileButton()),
              if (cards.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(ScSpace.gutter),
                  child: Text(l10n.careEmptyAll, style: context.text.bodyMedium),
                ),
              for (final Widget card in cards) enter(card),
              const SizedBox(height: ScSpace.m),
              Center(
                child: TextButton.icon(
                  onPressed: () => unawaited(SupportLines.show(context)),
                  icon: const Icon(Icons.support_rounded, size: 18),
                  label: Text(l10n.supportTitle),
                ),
              ),
              Center(
                child: TextButton.icon(
                  onPressed: () => unawaited(context.push('/ajustes')),
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: Text(l10n.careChooseModules),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
