import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';
import '../../core/navegacion/enlace_suite.dart';
import '../../core/navegacion/persistencia.dart';
import '../../features/acompanante/presentation/compra_screen.dart';
import '../../features/acompanante/presentation/rutinas_screen.dart';
import '../../features/body_metrics/presentation/cuerpo_screen.dart';
import '../../features/care/presentation/cuidado_screen.dart';
import '../../features/fasting/presentation/fasting_screen.dart';
import '../../features/nutrition_hydration/presentation/nutricion_screen.dart';
import '../../features/pet_gamification/presentation/nibi_screen.dart';
import '../../features/profile_goals/application/profile_queries.dart';
import '../../features/profile_goals/presentation/about_screen.dart';
import '../../features/profile_goals/presentation/app_icon_screen.dart';
import '../../features/profile_goals/presentation/app_settings_screen.dart';
import '../../features/profile_goals/presentation/hub_screen.dart';
import '../../features/profile_goals/presentation/onboarding_screen.dart';
import '../../features/profile_goals/presentation/perfil_yo_screen.dart';
import '../../features/profile_goals/presentation/privacy_policy_screen.dart';
import '../../features/profile_goals/presentation/temas_screen.dart';
import '../../features/protocol/presentation/protocol_planner_screen.dart';
import '../../features/quit/presentation/quit_detail_screen.dart';
import '../../features/quit/presentation/quit_screen.dart';
import '../../features/today/presentation/hoy_screen.dart';
import '../../shared/theme/sc_colors.dart';
import '../app_shell.dart';

/// Notificador de estado de onboarding para GoRouter.
class RouterNotifier extends ChangeNotifier {
  RouterNotifier(this._ref) {
    _ref.listen<AsyncValue<UserProfile?>>(userProfileStreamProvider, (previous, next) {
      final bool prevHasProfile = previous?.value != null;
      final bool nextHasProfile = next.value != null;
      final bool loadingEnded = (previous == null || previous.isLoading) && !next.isLoading;

      if (loadingEnded || (prevHasProfile != nextHasProfile)) {
        notifyListeners();
      }
    });
  }

  final Ref _ref;
  bool get hasProfile => _ref.read(userProfileStreamProvider).value != null;
  bool get isLoading => _ref.read(userProfileStreamProvider).isLoading;
}

final routerNotifierProvider = Provider<RouterNotifier>((ref) {
  final notifier = RouterNotifier(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});

/// Clave global del navegador raíz para gestionar navegación y retroceso desde cualquier punto.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final GlobalKey<NavigatorState> branchHoyKey = GlobalKey<NavigatorState>(debugLabel: 'branch_hoy');
final GlobalKey<NavigatorState> branchComerKey = GlobalKey<NavigatorState>(
  debugLabel: 'branch_comer',
);
final GlobalKey<NavigatorState> branchCuerpoKey = GlobalKey<NavigatorState>(
  debugLabel: 'branch_cuerpo',
);
final GlobalKey<NavigatorState> branchCuidadoKey = GlobalKey<NavigatorState>(
  debugLabel: 'branch_cuidado',
);
final GlobalKey<NavigatorState> branchNibiKey = GlobalKey<NavigatorState>(
  debugLabel: 'branch_nibi',
);

final List<GlobalKey<NavigatorState>> branchKeys = <GlobalKey<NavigatorState>>[
  branchHoyKey,
  branchComerKey,
  branchCuerpoKey,
  branchCuidadoKey,
  branchNibiKey,
];

/// Provider del enrutador central de NB SelfCare.
final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final RouterNotifier notifier = ref.watch(routerNotifierProvider);

  final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    // Abre en la última pestaña principal que se usó (Hoy la primera vez).
    initialLocation: MemoriaDeNavegacion.ramaInicial,
    refreshListenable: notifier,
    redirect: (BuildContext context, GoRouterState state) {
      // Enlaces `nb-selfcare://` de la suite (NB Spotlight, tablero de NB Hub): se traducen
      // antes que nada; la regla de bienvenida de abajo se aplica en la siguiente pasada.
      final String? enlace = rutaDesdeEnlaceSuite(state.uri);
      if (enlace != null) {
        // Una hoja o un cuadro abiertos se quedarían encima de la pantalla nueva.
        rootNavigatorKey.currentState?.popUntil((Route<void> r) => r is! PopupRoute);
        return enlace;
      }
      if (notifier.isLoading) return null;

      final bool hasProfile = notifier.hasProfile;
      final bool isOnboarding = state.matchedLocation == '/onboarding';

      if (!hasProfile && !isOnboarding) {
        return '/onboarding';
      }
      if (hasProfile && isOnboarding) {
        return '/hoy';
      }
      return null;
    },
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: rootNavigatorKey,
        builder:
            (BuildContext context, GoRouterState state, StatefulNavigationShell navigationShell) {
              return AppShell(navigationShell: navigationShell);
            },
        branches: <StatefulShellBranch>[
          // Pestaña 1: Hoy
          StatefulShellBranch(
            navigatorKey: branchHoyKey,
            routes: <RouteBase>[
              GoRoute(
                path: '/hoy',
                pageBuilder: (BuildContext context, GoRouterState state) =>
                    const NoTransitionPage(child: HoyScreen()),
              ),
            ],
          ),
          // Pestaña 2: Comer (Nutrición e Hidratación)
          StatefulShellBranch(
            navigatorKey: branchComerKey,
            routes: <RouteBase>[
              GoRoute(
                path: '/comer',
                pageBuilder: (BuildContext context, GoRouterState state) =>
                    const NoTransitionPage(child: NutricionScreen()),
              ),
            ],
          ),
          // Pestaña 3: Cuerpo (Báscula BLE, EMA, 13 Métricas y Cinta US Navy)
          StatefulShellBranch(
            navigatorKey: branchCuerpoKey,
            routes: <RouteBase>[
              GoRoute(
                path: '/cuerpo',
                pageBuilder: (BuildContext context, GoRouterState state) =>
                    const NoTransitionPage(child: CuerpoScreen()),
              ),
            ],
          ),
          // Pestaña 4: Cuidado (tratamientos, suelo pélvico, pausas, síntomas, chequeos…)
          StatefulShellBranch(
            navigatorKey: branchCuidadoKey,
            routes: <RouteBase>[
              GoRoute(
                path: '/cuidado',
                pageBuilder: (BuildContext context, GoRouterState state) =>
                    const NoTransitionPage(child: CuidadoScreen()),
              ),
            ],
          ),
          // Pestaña 5: Nibi (Mascota Reactiva, Tienda y Armario)
          StatefulShellBranch(
            navigatorKey: branchNibiKey,
            routes: <RouteBase>[
              GoRoute(
                path: '/nibi',
                pageBuilder: (BuildContext context, GoRouterState state) =>
                    const NoTransitionPage(child: NibiScreen()),
              ),
            ],
          ),
        ],
      ),

      // Rutas a pantalla completa sobre el navegador raíz
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ayuno',
        pageBuilder: (BuildContext context, GoRouterState state) => CustomTransitionPage<void>(
          key: state.pageKey,
          child: const FastingScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (context.sc.isFlat) {
              return child;
            }
            const begin = Offset(0.0, 1.0);
            const end = Offset.zero;
            final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
            final tween = Tween(begin: begin, end: end);
            return SlideTransition(position: tween.animate(curve), child: child);
          },
        ),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/onboarding',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: OnboardingScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/compra',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: CompraScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/rutinas',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: RutinasScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ajustes',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: AppSettingsScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ajustes/icono',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: AppIconScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ajustes/temas',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: TemasScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ajustes/hub',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: HubScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/ajustes/acerca',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: AboutScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/libre',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: QuitScreen()),
        routes: <RouteBase>[
          GoRoute(
            parentNavigatorKey: rootNavigatorKey,
            path: ':id',
            pageBuilder: (BuildContext context, GoRouterState state) => MaterialPage(
              key: state.pageKey,
              child: QuitDetailScreen(
                trackerId: int.tryParse(state.pathParameters['id'] ?? '') ?? -1,
              ),
            ),
          ),
        ],
      ),

      // El perfil se abre desde el avatar de cada cabecera, no desde la barra.
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/perfil',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: PerfilYoScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/privacidad',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: PrivacyPolicyScreen()),
      ),

      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/protocolo',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            const MaterialPage(child: ProtocolPlannerScreen()),
      ),
    ],
  );

  // Cada vez que cambia la pantalla se apunta la pestaña principal en uso.
  void apuntarRama() =>
      MemoriaDeNavegacion.recordarRama(router.routerDelegate.currentConfiguration.uri.path);
  router.routerDelegate.addListener(apuntarRama);
  ref.onDispose(() => router.routerDelegate.removeListener(apuntarRama));
  ref.onDispose(router.dispose);
  return router;
});
