import 'package:touchly/features/economy/economy_rules.dart';

/// Avancement des questions d'un thème possédé (RPC `get_my_theme_progress`).
class ThemeProgress {
  final String themeId;
  final int totalQuestions;
  final int availableQuestions;
  final int extensions;

  /// 'starter' (offert), 'points', 'legacy' (acheté avant la mise à jour)…
  final String unlockSource;
  final DateTime? unlockedAt;

  const ThemeProgress({
    required this.themeId,
    required this.totalQuestions,
    required this.availableQuestions,
    required this.extensions,
    required this.unlockSource,
    this.unlockedAt,
  });

  factory ThemeProgress.fromMap(Map<String, dynamic> m) => ThemeProgress(
        themeId: m['theme_id'] as String,
        totalQuestions: (m['total_questions'] as num?)?.toInt() ?? 0,
        availableQuestions: (m['available_questions'] as num?)?.toInt() ?? 0,
        extensions: (m['extensions'] as num?)?.toInt() ?? 0,
        unlockSource: m['unlock_source'] as String? ?? 'legacy',
        unlockedAt: DateTime.tryParse(m['unlocked_at']?.toString() ?? ''),
      );

  bool get isStarter => unlockSource == 'starter';

  bool get isComplete =>
      totalQuestions == 0 || availableQuestions >= totalQuestions;

  double get ratio =>
      totalQuestions == 0 ? 1 : (availableQuestions / totalQuestions).clamp(0.0, 1.0);

  /// Questions ajoutées par la prochaine extension.
  int get nextExtensionGain {
    if (isComplete) return 0;
    return EconomyRules.availableQuestions(totalQuestions, extensions + 1) -
        availableQuestions;
  }
}
