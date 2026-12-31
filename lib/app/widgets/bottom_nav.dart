import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/l10n/l10n.dart';
import '../../features/pet_gamification/application/pet_queries.dart';
import '../../shared/theme/sc_colors.dart';
import '../../shared/theme/sc_estilo.dart';
import '../../shared/theme/sc_theme.dart';
import '../../shared/theme/sc_tokens.dart';
import '../../shared/widgets/app_icons.dart';

class NavDestinationData {
  const NavDestinationData({required this.label, required this.icon, required this.activeIcon});

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Barra inferior de navegación.
///
/// Sólida (sin desenfoque de fondo: el blur se recalculaba en cada fotograma
/// del desplazamiento y era la mayor fuente de tirones en gama media). La
/// pestaña activa se marca con una píldora tonal que se desliza de una a otra.
class BottomNav extends ConsumerWidget {
  const BottomNav({super.key, required this.currentIndex, required this.onTap});

  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ScColors c = context.sc;
    final AsyncValue<PetStatusData?> petStatusAsync = ref.watch(petStatusStreamProvider);
    final String? rawPetName = petStatusAsync.value?.petName.trim();

    final AppLocalizations l10n = context.l10n;
    // Un nombre corto de mascota cabe en la barra; uno largo se sustituye por
    // la palabra genérica para que la etiqueta nunca se corte.
    final String petLabel = (rawPetName != null && rawPetName.isNotEmpty && rawPetName.length <= 9)
        ? rawPetName
        : l10n.navPet;

    final List<NavDestinationData> destinations = <NavDestinationData>[
      NavDestinationData(label: l10n.navHome, icon: AppIcons.hoy, activeIcon: AppIcons.hoyFilled),
      NavDestinationData(
        label: l10n.navFood,
        icon: AppIcons.comer,
        activeIcon: AppIcons.comerFilled,
      ),
      NavDestinationData(
        label: l10n.navBody,
        icon: AppIcons.cuerpo,
        activeIcon: AppIcons.cuerpoFilled,
      ),
      NavDestinationData(
        label: l10n.navCare,
        icon: AppIcons.cuidado,
        activeIcon: AppIcons.cuidadoFilled,
      ),
      NavDestinationData(label: petLabel, icon: AppIcons.nibi, activeIcon: AppIcons.nibiFilled),
    ];

    return Container(
      decoration: BoxDecoration(
        color: context.estilo.fondoAmbiente ? Colors.transparent : (c.isFlat ? c.bg : c.bg2),
        border: context.estilo.fondoAmbiente
            ? null
            : Border(
                top: BorderSide(color: c.isFlat ? c.line2 : c.line, width: c.isFlat ? 1.5 : 1),
              ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
          child: Row(
            children: <Widget>[
              for (int i = 0; i < destinations.length; i++)
                Expanded(
                  child: _NavItem(
                    data: destinations[i],
                    active: i == currentIndex,
                    onTap: () => onTap(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.data, required this.active, required this.onTap});

  final NavDestinationData data;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ScColors c = context.sc;
    final Duration duration = ScMotion.of(context, ScMotion.standard);
    final ScIndicadorNav indicador = context.estilo.indicadorNav;
    final bool solido = indicador == ScIndicadorNav.solido && !c.isFlat;
    final bool barra = indicador == ScIndicadorNav.barra;
    final Color color = active ? c.text : c.text3;
    final Color indicator = c.isFlat || barra
        ? Colors.transparent
        : (solido ? c.accent : c.accent.withValues(alpha: 0.18));

    return Semantics(
      selected: active,
      button: true,
      label: data.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              // Nítido señala la pestaña con una barra corta, no con relleno.
              if (barra)
                AnimatedContainer(
                  duration: duration,
                  curve: ScMotion.ease,
                  width: active ? 22 : 0,
                  height: 3,
                  decoration: BoxDecoration(
                    color: c.isFlat ? c.text : c.accent,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              AnimatedContainer(
                duration: duration,
                curve: ScMotion.ease,
                width: active ? 50 : 38,
                height: 30,
                decoration: BoxDecoration(
                  color: active ? indicator : Colors.transparent,
                  borderRadius: BorderRadius.circular(c.isFlat ? 6 : (solido ? 10 : 15)),
                  border: c.isFlat && active && !barra
                      ? Border.all(color: c.line2, width: 1.5)
                      : null,
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: duration,
                  child: Icon(
                    active ? data.activeIcon : data.icon,
                    key: ValueKey<bool>(active),
                    size: 22,
                    color: active && !c.isFlat ? (solido ? c.ink : c.accent) : color,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  data.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: ScFonts.ui,
                    fontSize: 11.5,
                    // Mismo peso activo e inactivo: la etiqueta no cambia de ancho al enfocar.
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
