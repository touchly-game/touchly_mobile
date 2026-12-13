import 'package:touchly/features/championship/championship_rules.dart';

/// Un championnat : une équipe fixe, un nom, des manches successives.
/// Appartient au compte connecté ; les participants sont les joueurs
/// physiques autour de la table (pas des comptes).
class Championship {
  final String id;
  final String name;
  final String emoji;
  final int colorIndex;
  final bool isFinished;
  final int roundsPlayed;
  final int totalPoints;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? finishedAt;
  final List<ChampionshipPlayer> players;

  /// Photo d'équipe (chemin dans Supabase Storage, bucket privé).
  final String? photoPath;

  /// Manches (du plus ancien au plus récent). Vide si non chargées.
  final List<ChampionshipRound> rounds;

  const Championship({
    required this.id,
    required this.name,
    required this.emoji,
    required this.colorIndex,
    required this.isFinished,
    required this.roundsPlayed,
    required this.totalPoints,
    required this.createdAt,
    required this.updatedAt,
    this.finishedAt,
    this.players = const [],
    this.rounds = const [],
    this.photoPath,
  });

  bool get hasPhoto => photoPath != null && photoPath!.isNotEmpty;

  bool get isActive => !isFinished;
  int get nextRoundNumber => roundsPlayed + 1;
  int get currentMultiplierTenths => ChampionshipRules.multiplierTenthsFor(roundsPlayed < 1 ? 1 : roundsPlayed);
  int get nextMultiplierTenths => ChampionshipRules.nextMultiplierTenths(roundsPlayed);
  ChampionshipRound? get lastRound => rounds.isEmpty ? null : rounds.last;

  ChampionshipPlayer? playerById(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Classement général. Calculé à partir des scores réellement
  /// enregistrés dans les manches quand elles sont chargées, sinon à
  /// partir des cumuls tenus par le serveur.
  List<PlayerStanding> get standings {
    final stats = <String, _Acc>{for (final p in players) p.id: _Acc()};
    if (rounds.isNotEmpty) {
      for (final r in rounds) {
        for (final s in r.scores) {
          final a = stats[s.playerId];
          if (a == null) continue;
          a.points += s.weightedScore;
          if (s.present) a.played++;
          if (s.isWinner) a.wins++;
          a.correct += s.correctAnswers;
        }
      }
    } else {
      for (final p in players) {
        stats[p.id]!
          ..points = p.totalPoints
          ..played = p.roundsPlayed
          ..wins = p.wins;
      }
    }

    final list = [
      for (final p in players)
        PlayerStanding(
          player: p,
          points: stats[p.id]!.points,
          roundsPlayed: stats[p.id]!.played,
          wins: stats[p.id]!.wins,
          correctAnswers: stats[p.id]!.correct,
          rank: 0,
        ),
    ]..sort((a, b) {
        final byPoints = b.points.compareTo(a.points);
        if (byPoints != 0) return byPoints;
        final byWins = b.wins.compareTo(a.wins);
        if (byWins != 0) return byWins;
        return a.player.position.compareTo(b.player.position);
      });

    // Rang partagé en cas d'égalité parfaite (points et victoires).
    final ranked = <PlayerStanding>[];
    for (var i = 0; i < list.length; i++) {
      final prev = i == 0 ? null : ranked[i - 1];
      final same = prev != null && prev.points == list[i].points && prev.wins == list[i].wins;
      ranked.add(list[i].withRank(same ? prev.rank : i + 1));
    }
    return ranked;
  }

  PlayerStanding? get leader {
    final s = standings;
    return (s.isEmpty || roundsPlayed == 0) ? null : s.first;
  }

  factory Championship.fromMap(Map<String, dynamic> m) {
    final players = ((m['championship_players'] as List?) ?? const [])
        .map((e) => ChampionshipPlayer.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    final rounds = ((m['championship_rounds'] as List?) ?? const [])
        .map((e) => ChampionshipRound.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList()
      ..sort((a, b) => a.roundNumber.compareTo(b.roundNumber));
    return Championship(
      id: m['id'] as String,
      name: m['name'] as String? ?? '',
      emoji: m['emoji'] as String? ?? '🏆',
      colorIndex: _int(m['color_index']),
      isFinished: m['status'] == 'finished',
      roundsPlayed: _int(m['rounds_played']),
      totalPoints: _int(m['total_points']),
      createdAt: _date(m['created_at']) ?? DateTime.now(),
      updatedAt: _date(m['updated_at']) ?? DateTime.now(),
      finishedAt: _date(m['finished_at']),
      players: players,
      rounds: rounds,
      photoPath: m['photo_path'] as String?,
    );
  }
}

class ChampionshipPlayer {
  final String id;
  final int position;
  final String name;
  final int totalPoints;
  final int roundsPlayed;
  final int wins;

  const ChampionshipPlayer({
    required this.id,
    required this.position,
    required this.name,
    this.totalPoints = 0,
    this.roundsPlayed = 0,
    this.wins = 0,
  });

  factory ChampionshipPlayer.fromMap(Map<String, dynamic> m) => ChampionshipPlayer(
        id: m['id'] as String,
        position: _int(m['position']),
        name: m['name'] as String? ?? '',
        totalPoints: _int(m['total_points']),
        roundsPlayed: _int(m['rounds_played']),
        wins: _int(m['wins']),
      );
}

/// Une manche validée. Jamais modifiée après coup.
class ChampionshipRound {
  final String id;
  final int roundNumber;
  final String clientRoundId;
  final int multiplierTenths;
  final int rawTeamScore;
  final int weightedTeamScore;
  final bool isMix;
  final String? themeId;
  final String? themeLabel;
  final int? questionsPlayed;
  final DateTime playedAt;
  final List<ChampionshipRoundScore> scores;

  const ChampionshipRound({
    required this.id,
    required this.roundNumber,
    required this.clientRoundId,
    required this.multiplierTenths,
    required this.rawTeamScore,
    required this.weightedTeamScore,
    required this.isMix,
    required this.playedAt,
    this.themeId,
    this.themeLabel,
    this.questionsPlayed,
    this.scores = const [],
  });

  String get multiplierLabel => ChampionshipRules.formatMultiplier(multiplierTenths);

  ChampionshipRoundScore? scoreOf(String playerId) {
    for (final s in scores) {
      if (s.playerId == playerId) return s;
    }
    return null;
  }

  ChampionshipRoundScore? get winner {
    for (final s in scores) {
      if (s.isWinner) return s;
    }
    return null;
  }

  factory ChampionshipRound.fromMap(Map<String, dynamic> m) => ChampionshipRound(
        id: m['id'] as String,
        roundNumber: _int(m['round_number']),
        clientRoundId: m['client_round_id'] as String? ?? '',
        multiplierTenths: _int(m['multiplier_tenths'], fallback: 10),
        rawTeamScore: _int(m['raw_team_score']),
        weightedTeamScore: _int(m['weighted_team_score']),
        isMix: m['mode'] == 'mix',
        themeId: m['theme_id'] as String?,
        themeLabel: m['theme_label'] as String?,
        questionsPlayed: m['questions_played'] == null ? null : _int(m['questions_played']),
        playedAt: _date(m['played_at']) ?? DateTime.now(),
        scores: ((m['championship_round_scores'] as List?) ?? const [])
            .map((e) => ChampionshipRoundScore.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class ChampionshipRoundScore {
  final String playerId;
  final bool present;
  final int correctAnswers;
  final int bombs;
  final bool isWinner;
  final int rawScore;
  final int weightedScore;

  const ChampionshipRoundScore({
    required this.playerId,
    required this.present,
    required this.correctAnswers,
    required this.bombs,
    required this.isWinner,
    required this.rawScore,
    required this.weightedScore,
  });

  bool get eliminated => bombs >= 3;

  factory ChampionshipRoundScore.fromMap(Map<String, dynamic> m) => ChampionshipRoundScore(
        playerId: m['player_id'] as String,
        present: m['present'] as bool? ?? true,
        correctAnswers: _int(m['correct_answers']),
        bombs: _int(m['bombs']),
        isWinner: m['is_winner'] as bool? ?? false,
        rawScore: _int(m['raw_score']),
        weightedScore: _int(m['weighted_score']),
      );
}

class PlayerStanding {
  final ChampionshipPlayer player;
  final int points;
  final int roundsPlayed;
  final int wins;
  final int correctAnswers;
  final int rank;

  const PlayerStanding({
    required this.player,
    required this.points,
    required this.roundsPlayed,
    required this.wins,
    required this.correctAnswers,
    required this.rank,
  });

  PlayerStanding withRank(int r) => PlayerStanding(
        player: player,
        points: points,
        roundsPlayed: roundsPlayed,
        wins: wins,
        correctAnswers: correctAnswers,
        rank: r,
      );
}

/// Résultat d'un joueur à la fin d'une partie (issu du moteur de jeu).
class PlayerGameResult {
  final int correctAnswers;
  final int bombs;
  final bool isWinner;
  const PlayerGameResult({required this.correctAnswers, required this.bombs, required this.isWinner});
}

/// Manche en préparation : créée au lancement de la partie, envoyée au
/// serveur uniquement quand la partie arrive à son terme.
class ChampionshipRoundDraft {
  final String championshipId;
  final String championshipName;
  final String championshipEmoji;
  final int colorIndex;

  /// Identifiant unique de cette manche (généré sur le téléphone) :
  /// garantit qu'elle ne sera jamais comptée deux fois.
  final String clientRoundId;

  /// Numéro attendu (le serveur attribue le numéro définitif).
  final int expectedRoundNumber;

  /// Joueurs présents, dans l'ordre transmis au moteur de jeu.
  final List<ChampionshipPlayer> presentPlayers;

  /// Tous les participants (les autres sont absents ce soir).
  final List<ChampionshipPlayer> allPlayers;

  final bool isMix;
  final String? themeId;
  final String? themeLabel;

  const ChampionshipRoundDraft({
    required this.championshipId,
    required this.championshipName,
    required this.championshipEmoji,
    required this.colorIndex,
    required this.clientRoundId,
    required this.expectedRoundNumber,
    required this.presentPlayers,
    required this.allPlayers,
    required this.isMix,
    this.themeId,
    this.themeLabel,
  });

  int get expectedMultiplierTenths => ChampionshipRules.multiplierTenthsFor(expectedRoundNumber);

  List<String> get presentNames => [for (final p in presentPlayers) p.name];

  /// Badge affiché pendant la partie : "🏆 Manche 3 · x1.2".
  String get badge =>
      '🏆 Manche $expectedRoundNumber · ${ChampionshipRules.formatMultiplier(expectedMultiplierTenths)}';

  /// Scores à envoyer au serveur. [results] suit l'ordre de [presentPlayers].
  List<Map<String, dynamic>> scoresPayload(List<PlayerGameResult> results) {
    if (results.length != presentPlayers.length) {
      throw ArgumentError('Résultats (${results.length}) ≠ joueurs présents (${presentPlayers.length})');
    }
    final presentIds = {for (final p in presentPlayers) p.id};
    return [
      for (var i = 0; i < presentPlayers.length; i++)
        {
          'player_id': presentPlayers[i].id,
          'present': true,
          'correct_answers': results[i].correctAnswers,
          'bombs': results[i].bombs,
          'is_winner': results[i].isWinner,
        },
      for (final p in allPlayers)
        if (!presentIds.contains(p.id))
          {'player_id': p.id, 'present': false, 'correct_answers': 0, 'bombs': 0, 'is_winner': false},
    ];
  }
}

int _int(Object? v, {int fallback = 0}) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? fallback;
  return fallback;
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

class _Acc {
  int points = 0;
  int played = 0;
  int wins = 0;
  int correct = 0;
}
