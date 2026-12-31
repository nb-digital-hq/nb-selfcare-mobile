import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/services/lectura_books.dart';
import '../../../../../shared/theme/sc_colors.dart';
import '../../../../../shared/theme/sc_tokens.dart';
import '../../../../../shared/utils/current_date_provider.dart';
import '../../../../../shared/widgets/health_card.dart';

/// Hábito «Leer» con NB Books Mobile (opt-in, apagado de fábrica). Sin NB Books en el
/// teléfono el interruptor queda deshabilitado con la explicación.
class BooksLecturaCard extends ConsumerStatefulWidget {
  const BooksLecturaCard({super.key});

  @override
  ConsumerState<BooksLecturaCard> createState() => _BooksLecturaCardState();
}

class _BooksLecturaCardState extends ConsumerState<BooksLecturaCard> {
  bool _activo = false;
  EstadoBooks? _estado;
  LecturaHoy? _lectura;
  // Al volver de NB Books (o tras instalarlo) el estado y los minutos cambian.
  late final AppLifecycleListener _ciclo = AppLifecycleListener(
    onResume: () => unawaited(_cargar()),
  );

  @override
  void initState() {
    super.initState();
    _ciclo;
    unawaited(_cargar());
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final LecturaBooks s = ref.read(lecturaBooksServiceProvider);
    final bool activo = await s.activo();
    final (EstadoBooks estado, LecturaHoy? lectura) = await s.leer(ref.read(currentDateProvider));
    if (!mounted) return;
    setState(() {
      _activo = activo && estado != EstadoBooks.ausente;
      _estado = estado;
      _lectura = lectura;
    });
  }

  Future<void> _cambiar(bool si) async {
    await ref.read(lecturaBooksServiceProvider).fijar(si);
    // Hábitos vuelve a pedir la lectura con el ajuste nuevo.
    ref.invalidate(lecturaBooksHoyProvider);
    await _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final AppLocalizations l10n = context.l10n;
    final ScColors c = context.sc;
    final EstadoBooks? e = _estado;
    final LecturaHoy? l = _lectura;
    final String? aviso = switch (e) {
      EstadoBooks.ausente => l10n.hubBooksAusente,
      EstadoBooks.sinPermiso when _activo => l10n.hubBooksSinPermiso,
      EstadoBooks.sinDatos when _activo => l10n.hubBooksSinDatos,
      EstadoBooks.listo when _activo && l != null => l10n.hubBooksHoy(
        l.minutosHoy,
        l.objetivo,
        l.rachaDias,
      ),
      _ => null,
    };
    return HealthCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(ScSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(l10n.hubBooksTitulo, style: context.text.titleMedium),
          const SizedBox(height: ScSpace.xs),
          Text(l10n.hubBooksTexto, style: context.text.bodySmall),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.hubBooksActivar),
            value: _activo,
            onChanged: e == null || e == EstadoBooks.ausente ? null : _cambiar,
          ),
          if (aviso != null) Text(aviso, style: context.text.bodySmall?.copyWith(color: c.text2)),
        ],
      ),
    );
  }
}
