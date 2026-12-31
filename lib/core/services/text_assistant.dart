import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/metabolic_phase.dart';
import '../l10n/l10n.dart';
import 'meal_phrase.dart';

export 'meal_phrase.dart' show ParsedMealItem;

/// Resultado de extracción sintáctica de comida.
class ParsedMealResult {
  const ParsedMealResult({required this.items});

  final List<ParsedMealItem> items;
}

/// Ánimo, energía, estrés y etiquetas sugeridos para una entrada del diario.
class JournalTextAnalysis {
  const JournalTextAnalysis({
    required this.moodScore,
    required this.energyLevel,
    required this.stressLevel,
    required this.tags,
    required this.oneLineInsight,
  });

  final int moodScore;
  final int energyLevel;
  final int stressLevel;

  /// Códigos estables (`calma_interior`…); la interfaz los traduce.
  final List<String> tags;
  final String oneLineInsight;
}

/// Vocabulario de un idioma para leer entradas del diario.
class _Lexico {
  const _Lexico({
    required this.positivas,
    required this.negativas,
    required this.energiaAlta,
    required this.energiaBaja,
    required this.estres,
    required this.calma,
  });

  final List<String> positivas;
  final List<String> negativas;
  final List<String> energiaAlta;
  final List<String> energiaBaja;
  final List<String> estres;
  final List<String> calma;
}

const Map<String, _Lexico> _lexicos = <String, _Lexico>{
  'es': _Lexico(
    positivas: <String>[
      'feliz',
      'contento',
      'tranquilo',
      'paz',
      'motivado',
      'alegría',
      'logro',
      'orgullo',
      'bien',
      'excelente',
    ],
    negativas: <String>[
      'triste',
      'desanimado',
      'mal',
      'enojado',
      'frustrado',
      'tristeza',
      'difícil',
      'duda',
    ],
    energiaAlta: <String>[
      'energía',
      'fuerza',
      'vitalidad',
      'activo',
      'ágil',
      'imparable',
      'entrené',
    ],
    energiaBaja: <String>[
      'cansado',
      'agotado',
      'fatiga',
      'pesado',
      'sueño',
      'exhausto',
      'sin fuerza',
    ],
    estres: <String>[
      'estrés',
      'estresado',
      'agobio',
      'presión',
      'tensión',
      'urgente',
      'ansiedad',
      'sobrecarga',
    ],
    calma: <String>['relajado', 'descanso', 'tranquilidad'],
  ),
  'en': _Lexico(
    positivas: <String>[
      'happy',
      'glad',
      'calm',
      'peace',
      'motivated',
      'joy',
      'proud',
      'good',
      'great',
      'excellent',
    ],
    negativas: <String>[
      'sad',
      'down',
      'bad',
      'angry',
      'frustrated',
      'sadness',
      'hard',
      'difficult',
      'doubt',
    ],
    energiaAlta: <String>[
      'energy',
      'strong',
      'vitality',
      'active',
      'unstoppable',
      'trained',
      'workout',
    ],
    energiaBaja: <String>['tired', 'exhausted', 'fatigue', 'heavy', 'sleepy', 'drained'],
    estres: <String>[
      'stress',
      'stressed',
      'overwhelmed',
      'pressure',
      'tension',
      'urgent',
      'anxiety',
      'overload',
    ],
    calma: <String>['relaxed', 'rest', 'rested', 'tranquil'],
  ),
  'pt': _Lexico(
    positivas: <String>[
      'feliz',
      'contente',
      'tranquilo',
      'paz',
      'motivado',
      'alegria',
      'conquista',
      'orgulho',
      'bem',
      'ótimo',
      'excelente',
    ],
    negativas: <String>[
      'triste',
      'desanimado',
      'mal',
      'irritado',
      'frustrado',
      'tristeza',
      'difícil',
      'dúvida',
    ],
    energiaAlta: <String>[
      'energia',
      'força',
      'vitalidade',
      'ativo',
      'ágil',
      'imparável',
      'treinei',
    ],
    energiaBaja: <String>[
      'cansado',
      'esgotado',
      'fadiga',
      'pesado',
      'sono',
      'exausto',
      'sem força',
    ],
    estres: <String>[
      'estresse',
      'stress',
      'estressado',
      'sobrecarregado',
      'pressão',
      'tensão',
      'urgente',
      'ansiedade',
    ],
    calma: <String>['relaxado', 'descanso', 'tranquilidade'],
  ),
};

/// Asistente de texto 100 % local y determinista (ADR-03).
///
/// * Extrae alimentos y gramos de una frase ("200 g de pollo y una manzana").
/// * Sugiere ánimo, energía, estrés y etiquetas para una entrada del diario.
/// * Redacta el saludo contextual de Nibi.
///
/// Entiende español, inglés y portugués; no usa ningún modelo de lenguaje.
class TextAssistant {
  const TextAssistant();

  static _Lexico _lexico(String idioma) => _lexicos[idioma] ?? _lexicos['es']!;

  /// Extrae los componentes de una comida a partir de texto libre en [idioma].
  Future<ParsedMealResult> parseMealText(String rawText, {String idioma = 'es'}) async {
    final String trimmed = rawText.trim();
    if (trimmed.isEmpty) return const ParsedMealResult(items: <ParsedMealItem>[]);
    return ParsedMealResult(items: MealPhrase.parse(trimmed, idioma));
  }

  /// Sugiere ánimo, energía, estrés y etiquetas para una entrada del diario.
  Future<JournalTextAnalysis> analyzeJournal(String text, AppLocalizations l10n) async {
    final String trimmed = text.trim();
    if (trimmed.isEmpty) {
      return JournalTextAnalysis(
        moodScore: 3,
        energyLevel: 3,
        stressLevel: 2,
        tags: const <String>['calma'],
        oneLineInsight: l10n.journalInsightEmpty,
      );
    }
    return _analyzeJournal(trimmed, _lexico(l10n.localeName), l10n);
  }

  JournalTextAnalysis _analyzeJournal(String text, _Lexico lx, AppLocalizations l10n) {
    final String lower = text.toLowerCase();
    bool contiene(String palabra) =>
        RegExp('(^|[^\\p{L}])${RegExp.escape(palabra)}', unicode: true).hasMatch(lower);

    int mood = 3;
    int energy = 3;
    int stress = 2;
    final List<String> tags = <String>[];

    final int posCount = lx.positivas.where(contiene).length;
    final int negCount = lx.negativas.where(contiene).length;
    if (posCount > negCount) {
      mood = (3 + posCount).clamp(1, 5);
      tags.add('calma_interior');
    } else if (negCount > posCount) {
      mood = (3 - negCount).clamp(1, 5);
      tags.add('gestion_emocional');
    }

    if (lx.energiaAlta.any(contiene)) {
      energy = 5;
      tags.add('alta_energia');
    } else if (lx.energiaBaja.any(contiene)) {
      energy = 2;
      tags.add('recuperacion_fisica');
    }

    if (lx.estres.any(contiene)) {
      stress = 4;
      tags.add('sobrecarga_mental');
    } else if (lx.calma.any(contiene)) {
      stress = 1;
      tags.add('descanso_reparador');
    }

    if (tags.isEmpty) tags.add('reflexion_personal');

    final String insight;
    if (mood >= 4 && energy >= 4) {
      insight = l10n.journalInsightGreat;
    } else if (stress >= 4) {
      insight = l10n.journalInsightStress;
    } else if (energy <= 2) {
      insight = l10n.journalInsightTired;
    } else {
      insight = l10n.journalInsightDefault;
    }

    return JournalTextAnalysis(
      moodScore: mood,
      energyLevel: energy,
      stressLevel: stress,
      tags: tags.take(3).toList(),
      oneLineInsight: insight,
    );
  }

  /// Saludo de Nibi en Inicio, elegido por el estado del día y por la hora.
  ///
  /// [variationSeed] cambia en cada visita a Inicio para que el mensaje varíe
  /// sin dejar de corresponder al estado de la persona.
  static String buildNibiGreeting({
    required AppLocalizations l10n,
    double? sleepHours,
    double? fastingHours,
    int? waterMl,
    int? waterGoalMl,
    double? weightTrendDelta7d,
    int? streak,
    required int hourOfDay,
    int variationSeed = 0,
  }) {
    final int safeSeed = variationSeed.abs();
    final int h = hourOfDay;
    String pick(List<String> pool) => pool[safeSeed % pool.length];

    final MetabolicPhase? phase = fastingHours == null
        ? null
        : MetabolicPhase.forHours(fastingHours);
    if (phase == MetabolicPhase.autophagy) {
      return pick(<String>[l10n.nibiGreetAutophagy0, l10n.nibiGreetAutophagy1]);
    }
    if (phase == MetabolicPhase.ketosis) {
      return pick(<String>[l10n.nibiGreetKetosis0, l10n.nibiGreetKetosis1]);
    }
    if (phase == MetabolicPhase.fatBurning) {
      return pick(<String>[
        l10n.nibiGreetFatBurning0,
        l10n.nibiGreetFatBurning1,
        l10n.nibiGreetFatBurning2,
      ]);
    }
    if (waterMl != null && waterGoalMl != null && waterMl >= waterGoalMl) {
      return pick(<String>[
        l10n.nibiGreetWater0,
        l10n.nibiGreetWater1,
        l10n.nibiGreetWater2,
        l10n.nibiGreetWater3,
      ]);
    }
    if (sleepHours != null && sleepHours >= 7.5) {
      return pick(<String>[
        l10n.nibiGreetSleep0,
        l10n.nibiGreetSleep1,
        l10n.nibiGreetSleep2,
        l10n.nibiGreetSleep3,
      ]);
    }
    if (streak != null && streak >= 5) {
      return pick(<String>[
        l10n.nibiGreetStreak0(streak),
        l10n.nibiGreetStreak1(streak),
        l10n.nibiGreetStreak2(streak),
        l10n.nibiGreetStreak3(streak),
      ]);
    }
    if (weightTrendDelta7d != null && weightTrendDelta7d < -0.2) {
      return pick(<String>[l10n.nibiGreetTrend0, l10n.nibiGreetTrend1, l10n.nibiGreetTrend2]);
    }
    if (variationSeed == 0) {
      return l10n.nibiGreetHello;
    }
    if (h >= 5 && h < 12) {
      return pick(<String>[
        l10n.nibiGreetMorning0,
        l10n.nibiGreetMorning1,
        l10n.nibiGreetMorning2,
        l10n.nibiGreetMorning3,
      ]);
    } else if (h >= 12 && h < 19) {
      return pick(<String>[
        l10n.nibiGreetAfternoon0,
        l10n.nibiGreetAfternoon1,
        l10n.nibiGreetAfternoon2,
        l10n.nibiGreetAfternoon3,
      ]);
    }
    return pick(<String>[
      l10n.nibiGreetNight0,
      l10n.nibiGreetNight1,
      l10n.nibiGreetNight2,
      l10n.nibiGreetNight3,
    ]);
  }
}

final textAssistantProvider = Provider<TextAssistant>((Ref ref) => const TextAssistant());
