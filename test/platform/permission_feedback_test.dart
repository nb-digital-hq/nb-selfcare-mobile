import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nb_selfcare/core/l10n/delegados.dart';
import 'package:nb_selfcare/core/l10n/l10n.dart';
import 'package:nb_selfcare/core/platform/permission_feedback.dart';
import 'package:nb_selfcare/core/platform/system_permissions.dart';

class _FakePermissions implements SystemPermissions {
  _FakePermissions({required this.grant});

  final bool grant;
  int settingsOpened = 0;
  final List<AppPermission> requested = <AppPermission>[];

  @override
  Future<bool> isGranted(AppPermission permission) async => grant;

  @override
  Future<bool> request(AppPermission permission) async {
    requested.add(permission);
    return grant;
  }

  @override
  Future<bool> openAppSettings() async {
    settingsOpened++;
    return true;
  }

  @override
  Future<String?> consumeLaunchAction() async => null;
}

Future<BuildContext> _pumpApp(WidgetTester tester, Locale locale) async {
  late BuildContext ctx;
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      localizationsDelegates: kDelegadosDeIdioma,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (BuildContext context) {
            ctx = context;
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  return ctx;
}

void main() {
  testWidgets('concedido: no se muestra ningún aviso', (WidgetTester tester) async {
    final BuildContext ctx = await _pumpApp(tester, const Locale('es'));
    final _FakePermissions perms = _FakePermissions(grant: true);
    final bool ok = await requestPermissionWithFeedback(ctx, perms, AppPermission.microphone);
    await tester.pump();
    expect(ok, isTrue);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('negado: aviso visible con camino a Ajustes (nunca en silencio)', (
    WidgetTester tester,
  ) async {
    final BuildContext ctx = await _pumpApp(tester, const Locale('es'));
    final _FakePermissions perms = _FakePermissions(grant: false);
    final bool ok = await requestPermissionWithFeedback(ctx, perms, AppPermission.notifications);
    await tester.pumpAndSettle();
    expect(ok, isFalse);
    expect(perms.requested, <AppPermission>[AppPermission.notifications]);
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.tap(find.text('Abrir ajustes'));
    await tester.pump();
    expect(perms.settingsOpened, 1);
  });

  for (final Locale locale in const <Locale>[Locale('es'), Locale('en'), Locale('pt')]) {
    testWidgets(
      'cada permiso tiene mensaje con prefijo NB o explicación (${locale.languageCode})',
      (WidgetTester tester) async {
        final BuildContext ctx = await _pumpApp(tester, locale);
        final AppLocalizations l10n = ctx.l10n;
        for (final AppPermission p in AppPermission.values) {
          expect(permissionDeniedMessage(l10n, p), isNotEmpty);
        }
        expect(l10n.cuerpoScalePermissionDenied, contains('NB SelfCare'));
        expect(l10n.permissionOpenSettings, isNotEmpty);
      },
    );
  }
}
