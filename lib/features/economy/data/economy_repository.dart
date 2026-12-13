import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/models/app_theme.dart';
import 'package:touchly/core/models/question.dart';
import 'package:touchly/features/economy/economy_rules.dart';
import 'package:touchly/features/economy/models/theme_progress.dart';
import 'package:touchly/features/economy/models/wallet.dart';

/// Accès serveur pour tout ce qui touche aux points, thèmes et questions.
///
/// Toutes les opérations sensibles (gain de points, déblocages, achats)
/// passent par des fonctions SQL sécurisées : l'app ne peut jamais
/// modifier directement un solde ou un thème possédé.
class EconomyRepository {
  EconomyRepository._();
  static final EconomyRepository instance = EconomyRepository._();

  SupabaseClient get _db => Supabase.instance.client;
  bool get _signedIn => _db.auth.currentUser != null;

  // ── Lecture ────────────────────────────────────────────────

  Future<Wallet> fetchWallet() async {
    if (!_signedIn) return Wallet.empty;
    try {
      final res = await _db.rpc('get_wallet');
      return Wallet.fromMap(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      debugPrint('get_wallet: $e');
      return Wallet.empty;
    }
  }

  /// Avancement des questions de chaque thème possédé, indexé par id.
  Future<Map<String, ThemeProgress>> fetchThemeProgress() async {
    if (!_signedIn) return {};
    try {
      final rows = await _db.rpc('get_my_theme_progress') as List;
      final list = rows
          .map((e) => ThemeProgress.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
      return {for (final p in list) p.themeId: p};
    } catch (e) {
      debugPrint('get_my_theme_progress: $e');
      return {};
    }
  }

  Future<List<AppTheme>> fetchActiveThemes() async {
    final rows = await _db
        .from('themes')
        .select('*')
        .eq('is_active', true)
        .order('created_at', ascending: false);
    return rows.map(AppTheme.fromMap).toList();
  }

  Future<List<AppTheme>> fetchThemesByIds(List<String> ids) async {
    if (ids.isEmpty) return [];
    final rows = await _db.from('themes').select('*').inFilter('id', ids);
    return rows.map(AppTheme.fromMap).toList();
  }

  Future<AppTheme?> fetchTheme(String id) async {
    final row = await _db.from('themes').select('*').eq('id', id).maybeSingle();
    return row == null ? null : AppTheme.fromMap(row);
  }

  /// Questions jouables (part débloquée uniquement), dans l'ordre serveur.
  Future<List<Question>> fetchPlayableQuestions(String themeId) async {
    final rows = await _db.rpc('get_playable_questions', params: {'p_theme_id': themeId}) as List;
    return rows
        .map((e) => Question.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  // ── Pack de départ ─────────────────────────────────────────

  /// Offre les 3 thèmes de départ (sans effet si déjà fait).
  Future<void> grantStarterPack({String? demoThemeId}) async {
    if (!_signedIn) return;
    try {
      await _db.rpc('grant_starter_pack', params: {'p_demo_theme_id': demoThemeId});
    } catch (e) {
      debugPrint('grant_starter_pack: $e');
    }
  }

  // ── Contenu 18+ ────────────────────────────────────────────

  /// Le compte a-t-il déclaré être majeur ? (liée au compte, côté serveur)
  Future<bool> fetchAdultConfirmation() async {
    if (!_signedIn) return false;
    final res = await _db.rpc('get_adult_confirmation');
    return res == true;
  }

  /// Enregistre la déclaration de majorité sur le compte.
  Future<void> confirmAdultContent() async {
    await _db.rpc('confirm_adult_content');
  }

  // ── Déblocages ─────────────────────────────────────────────

  Future<UnlockResult> unlockTheme(String themeId) =>
      _unlock('unlock_theme', themeId);

  Future<UnlockResult> unlockExtension(String themeId) =>
      _unlock('unlock_extension', themeId);

  Future<UnlockResult> _unlock(String fn, String themeId) async {
    try {
      final res = await _db.rpc(fn, params: {'p_theme_id': themeId});
      return UnlockResult.fromMap(Map<String, dynamic>.from(res as Map));
    } catch (e) {
      debugPrint('$fn: $e');
      return const UnlockResult(ok: false, error: UnlockError.network);
    }
  }

  // ── Parties ────────────────────────────────────────────────

  /// Démarre une partie côté serveur (nécessaire pour gagner des points).
  Future<String?> startGameSession(String themeId) async {
    if (!_signedIn) return null;
    try {
      final id = await _db.rpc('start_game_session', params: {'p_theme_id': themeId});
      return id as String?;
    } catch (e) {
      debugPrint('start_game_session: $e');
      return null;
    }
  }

  /// Démarre une partie Touchly Mix : le serveur calcule le nombre de
  /// questions prévues à partir de TOUS les thèmes du mix (points
  /// proportionnels aux questions jouées).
  Future<MixSessionStart?> startMixGameSession(List<String> themeIds) async {
    if (!_signedIn) return null;
    try {
      final res = await _db.rpc('start_mix_game_session', params: {'p_theme_ids': themeIds});
      final map = Map<String, dynamic>.from(res as Map);
      return MixSessionStart(
        sessionId: map['session_id'] as String,
        target: (map['target'] as num).toInt(),
      );
    } catch (e) {
      debugPrint('start_mix_game_session: $e');
      return null;
    }
  }

  /// Termine la partie : le serveur calcule et crédite les points.
  Future<GameReward?> finishGameSession(
    String sessionId, {
    required int questionsPlayed,
    int demoQuestions = 0,
  }) async {
    try {
      final res = await _db.rpc('finish_game_session', params: {
        'p_session_id': sessionId,
        'p_questions_played': questionsPlayed,
        'p_demo_questions': demoQuestions,
      });
      final map = Map<String, dynamic>.from(res as Map);
      if (map['ok'] != true) return null;
      return GameReward.fromMap(map);
    } catch (e) {
      debugPrint('finish_game_session: $e');
      return null;
    }
  }
}

/// Partie Mix démarrée côté serveur.
class MixSessionStart {
  final String sessionId;

  /// Nombre de questions prévues (figé par le serveur).
  final int target;
  const MixSessionStart({required this.sessionId, required this.target});
}

/// Points crédités à la fin d'une partie.
class GameReward {
  final int points;
  final int played;
  final int target;
  final int balance;

  const GameReward({
    required this.points,
    required this.played,
    required this.target,
    required this.balance,
  });

  factory GameReward.fromMap(Map<String, dynamic> m) => GameReward(
        points: (m['points'] as num?)?.toInt() ?? 0,
        played: (m['played'] as num?)?.toInt() ?? 0,
        target: (m['target'] as num?)?.toInt() ?? EconomyRules.questionsPerGame,
        balance: (m['balance'] as num?)?.toInt() ?? 0,
      );
}

enum UnlockError {
  notAuthenticated,
  insufficientPoints,
  needThemeUnlock,
  maxReached,
  alreadyOwned,
  notOwned,
  themeNotFound,
  adultConfirmationRequired,
  network,
}

class UnlockResult {
  final bool ok;
  final UnlockError? error;
  final int? balance;
  final int? price;

  const UnlockResult({required this.ok, this.error, this.balance, this.price});

  factory UnlockResult.fromMap(Map<String, dynamic> m) => UnlockResult(
        ok: m['ok'] == true,
        error: _parseError(m['error'] as String?),
        balance: (m['balance'] as num?)?.toInt(),
        price: (m['price'] as num?)?.toInt(),
      );

  static UnlockError? _parseError(String? code) {
    switch (code) {
      case null:
        return null;
      case 'not_authenticated':
        return UnlockError.notAuthenticated;
      case 'insufficient_points':
        return UnlockError.insufficientPoints;
      case 'need_theme_unlock':
        return UnlockError.needThemeUnlock;
      case 'max_reached':
        return UnlockError.maxReached;
      case 'already_owned':
        return UnlockError.alreadyOwned;
      case 'not_owned':
        return UnlockError.notOwned;
      case 'theme_not_found':
        return UnlockError.themeNotFound;
      case 'adult_confirmation_required':
        return UnlockError.adultConfirmationRequired;
      default:
        return UnlockError.network;
    }
  }

  /// Message prêt à afficher.
  String get message {
    switch (error) {
      case null:
        return 'C\'est débloqué !';
      case UnlockError.notAuthenticated:
        return 'Connecte-toi pour utiliser tes points.';
      case UnlockError.insufficientPoints:
        final missing = (price ?? 0) - (balance ?? 0);
        return missing > 0
            ? 'Il te manque $missing pts. Joue une partie pour en gagner !'
            : 'Solde de points insuffisant.';
      case UnlockError.needThemeUnlock:
        return 'Débloque d\'abord un nouveau thème : chaque thème débloqué '
            'te donne droit à 1 extension de questions.';
      case UnlockError.maxReached:
        return 'Toutes les questions de ce thème sont déjà débloquées.';
      case UnlockError.alreadyOwned:
        return 'Tu as déjà ce thème.';
      case UnlockError.notOwned:
        return 'Débloque ce thème avant d\'ajouter des questions.';
      case UnlockError.themeNotFound:
        return 'Ce thème n\'est plus disponible.';
      case UnlockError.adultConfirmationRequired:
        return 'Ce thème est réservé aux adultes : confirme d\'abord avoir 18 ans ou plus.';
      case UnlockError.network:
        return 'Connexion impossible. Réessaie dans un instant.';
    }
  }
}
