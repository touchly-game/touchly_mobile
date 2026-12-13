// ─────────────────────────────────────────────────────────────
//  Rappels « reviens jouer » calculés sur le téléphone.
//
//  Logique pure (aucun plugin) : à partir de ce que l'appli sait du joueur
//  (prénom, championnat en cours, points…), on prépare quelques rappels
//  espacés, toujours en fin de journée. À chaque ouverture de l'appli, tout
//  est recalculé à partir de maintenant : un joueur qui revient ne reçoit
//  donc jamais ces rappels. Un joueur absent en reçoit au plus 4 sur un mois,
//  puis plus rien.
// ─────────────────────────────────────────────────────────────

/// Championnat en cours, tel que mémorisé pour les rappels.
class ReminderChampionship {
  final String id;
  final String name;
  final String emoji;

  /// Numéro de la prochaine manche.
  final int nextRound;

  /// Joueur en tête (null si aucune manche jouée).
  final String? leaderName;
  final int leaderPoints;

  /// Multiplicateur de la prochaine manche, en dixièmes (13 = ×1,3).
  final int nextMultiplierTenths;

  const ReminderChampionship({
    required this.id,
    required this.name,
    required this.emoji,
    required this.nextRound,
    this.leaderName,
    this.leaderPoints = 0,
    this.nextMultiplierTenths = 10,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'emoji': emoji,
        'nextRound': nextRound,
        'leaderName': leaderName,
        'leaderPoints': leaderPoints,
        'nextMultiplierTenths': nextMultiplierTenths,
      };

  static ReminderChampionship? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! String || name is! String) return null;
    return ReminderChampionship(
      id: id,
      name: name,
      emoji: json['emoji'] as String? ?? '🏆',
      nextRound: (json['nextRound'] as num?)?.toInt() ?? 1,
      leaderName: json['leaderName'] as String?,
      leaderPoints: (json['leaderPoints'] as num?)?.toInt() ?? 0,
      nextMultiplierTenths: (json['nextMultiplierTenths'] as num?)?.toInt() ?? 10,
    );
  }
}

/// Ce que l'appli sait du joueur au moment de préparer les rappels.
class ReminderContext {
  final String firstName;
  final ReminderChampionship? championship;
  final int pointsBalance;

  /// Un thème (non réservé aux adultes) que ses points suffisent à débloquer.
  final String? affordableThemeName;
  final String? affordableThemeEmoji;

  const ReminderContext({
    this.firstName = '',
    this.championship,
    this.pointsBalance = 0,
    this.affordableThemeName,
    this.affordableThemeEmoji,
  });

  static const empty = ReminderContext();

  Map<String, dynamic> toJson() => {
        'firstName': firstName,
        'championship': championship?.toJson(),
        'pointsBalance': pointsBalance,
        'affordableThemeName': affordableThemeName,
        'affordableThemeEmoji': affordableThemeEmoji,
      };

  static ReminderContext fromJson(Object? json) {
    if (json is! Map) return empty;
    return ReminderContext(
      firstName: json['firstName'] as String? ?? '',
      championship: ReminderChampionship.fromJson(json['championship']),
      pointsBalance: (json['pointsBalance'] as num?)?.toInt() ?? 0,
      affordableThemeName: json['affordableThemeName'] as String?,
      affordableThemeEmoji: json['affordableThemeEmoji'] as String?,
    );
  }
}

enum ReminderKind { championship, comeback }

/// Un rappel prêt à être programmé.
class PlannedReminder {
  final int id;
  final DateTime at; // heure locale du téléphone
  final String title;
  final String body;
  final ReminderKind kind;

  /// Écran à ouvrir au clic : `home`, `store` ou `championship:<id>`.
  final String route;

  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.kind,
    required this.route,
  });

  @override
  String toString() => '#$id ${at.toIso8601String()} [$kind] $title — $body ($route)';
}

class ReminderPlanner {
  ReminderPlanner._();

  /// Identifiants réservés aux rappels (annulés puis reprogrammés à chaque fois).
  static const firstId = 1000;
  static const lastId = 1011;

  /// Pas de rappel dans les 3 heures qui suivent l'utilisation de l'appli.
  static const _minDelay = Duration(hours: 3);

  static List<PlannedReminder> plan({
    required ReminderContext context,
    required DateTime now,
    required bool championshipEnabled,
    required bool comebackEnabled,
  }) {
    final out = <PlannedReminder>[];
    var nextId = firstId;
    // Choix des textes : stable pour une même journée, varié d'un jour à l'autre.
    final seed = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;

    void add(DateTime? at, ReminderKind kind, (String, String) msg, String route) {
      if (at == null || at.isBefore(now.add(_minDelay))) return;
      // Jamais deux rappels le même jour.
      if (out.any((r) => _sameDay(r.at, at))) return;
      out.add(PlannedReminder(id: nextId++, at: at, title: msg.$1, body: msg.$2, kind: kind, route: route));
    }

    final name = _cleanName(context.firstName);
    final champ = context.championship;
    final hasChamp = championshipEnabled && champ != null;

    // ── Championnat en cours : 2 rappels (J+2 et J+6) ──
    if (hasChamp) {
      final route = 'championship:${champ.id}';
      add(_at(now, 2, 19, 0), ReminderKind.championship, ReminderMessages.championshipFirst(champ, name, seed), route);
      add(_at(now, 6, 18, 30), ReminderKind.championship, ReminderMessages.championshipSecond(champ, name, seed), route);
    }

    // ── Petits rappels pour rejouer : de moins en moins souvent, puis stop ──
    if (comebackEnabled) {
      if (!hasChamp) {
        add(_at(now, 3, 19, 0), ReminderKind.comeback, ReminderMessages.early(name, seed), 'home');
      }
      // Autour de J+7 (ou J+13 après les rappels du championnat) :
      // le vendredi ou le samedi soir, moment idéal pour jouer entre amis.
      final weekend = _nextWeekendEvening(now, from: hasChamp ? 12 : 6);
      add(weekend.$1, ReminderKind.comeback, ReminderMessages.weekend(name, isFriday: weekend.$2, seed: seed), 'home');

      // J+16 : des points qui dorment ? Sinon un rappel tout simple.
      final pointsMsg = ReminderMessages.points(context, name);
      add(
        _at(now, 16, 19, 0),
        ReminderKind.comeback,
        pointsMsg ?? ReminderMessages.middle(name, seed),
        pointsMsg != null ? 'store' : 'home',
      );

      // J+30 : dernier rappel, puis plus rien tant que le joueur ne revient pas.
      add(_at(now, 30, 18, 0), ReminderKind.comeback, ReminderMessages.last(name, seed), 'home');
    }

    out.sort((a, b) => a.at.compareTo(b.at));
    return out;
  }

  // ── Dates ──
  static DateTime _at(DateTime now, int days, int hour, int minute) =>
      DateTime(now.year, now.month, now.day + days, hour, minute);

  /// Premier vendredi (18 h 30) ou samedi (18 h) à partir de J+[from].
  /// Renvoie (date, estUnVendredi).
  static (DateTime, bool) _nextWeekendEvening(DateTime now, {required int from}) {
    for (var d = from; d < from + 7; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      if (day.weekday == DateTime.friday) return (DateTime(day.year, day.month, day.day, 18, 30), true);
      if (day.weekday == DateTime.saturday) return (DateTime(day.year, day.month, day.day, 18, 0), false);
    }
    return (_at(now, from, 19, 0), false);
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  /// Prénom propre (pas d'adresse e-mail, pas trop long).
  static String _cleanName(String raw) {
    final n = raw.trim();
    if (n.isEmpty || n.contains('@') || n.length > 20) return '';
    return n[0].toUpperCase() + n.substring(1);
  }
}

// ─────────────────────────────────────────────────────────────
//  Les textes : courts, complices, dans l'esprit du jeu.
//  Jamais de contenu 18+ (visible sur l'écran verrouillé).
// ─────────────────────────────────────────────────────────────
class ReminderMessages {
  ReminderMessages._();

  static T _pick<T>(List<T> list, int seed) => list[seed.abs() % list.length];

  /// « Prénom, suite… » ou « Suite… » (majuscule) quand le prénom est inconnu.
  static String _lead(String name, String rest) =>
      name.isEmpty ? (rest.isEmpty ? rest : rest[0].toUpperCase() + rest.substring(1)) : '$name, $rest';

  static String _multiplier(int tenths) {
    final whole = tenths ~/ 10;
    final dec = tenths % 10;
    return dec == 0 ? '×$whole' : '×$whole,$dec';
  }

  static (String, String) championshipFirst(ReminderChampionship c, String name, int seed) {
    final title = '${c.emoji} ${c.name}';
    final leader = c.leaderName?.trim() ?? '';
    if (leader.isNotEmpty && c.leaderPoints > 0) {
      return _pick([
        (title, '$leader mène avec ${c.leaderPoints} pts… Qui ose la revanche à la manche ${c.nextRound} ? 🔥'),
        (title, _lead(name, '$leader est en tête. La manche ${c.nextRound} peut tout changer 👀')),
      ], seed);
    }
    return _pick([
      (title, 'La manche ${c.nextRound} n\'attend plus que vous. Qui prend la tête ? 🏁'),
      (title, _lead(name, 'votre championnat est prêt : on lance la manche ${c.nextRound} ? 🎲')),
    ], seed);
  }

  static (String, String) championshipSecond(ReminderChampionship c, String name, int seed) {
    final title = '⏳ ${c.name} : la suite ?';
    if (c.nextMultiplierTenths > 10) {
      return (
        title,
        'Manche ${c.nextRound} : les points comptent ${_multiplier(c.nextMultiplierTenths)}. '
            'Le classement peut encore basculer 👀',
      );
    }
    return _pick([
      (title, 'Le classement est figé depuis une semaine. Une manche ce week-end ? 🃏'),
      (title, _lead(name, 'le trophée n\'a pas encore de propriétaire 🏆')),
    ], seed);
  }

  static (String, String) early(String name, int seed) => _pick([
        ('🃏 Une petite partie ?', _lead(name, 'tes potes sont dispos ce soir ? 3 cartes, 1 question, fous rires garantis.')),
        ('🖐️ Les mains s\'impatientent', 'Une manche rapide avant le dîner ? Le premier qui touche la bonne carte gagne !'),
        ('👋 On joue ce soir ?', 'Plein de questions t\'attendent dans tes thèmes. A, B ou C ?'),
      ], seed);

  static (String, String) weekend(String name, {required bool isFriday, required int seed}) => isFriday
      ? _pick([
          ('🍹 C\'est vendredi !', 'Apéro + Touchly = le combo parfait. Qui lance la première manche ?'),
          ('🎉 Vendredi soir, enfin', _lead(name, 'sors les cartes : ce soir, c\'est toi l\'animateur.')),
        ], seed)
      : _pick([
          ('🎉 Soirée entre potes ?', 'Touchly s\'occupe de l\'ambiance. Toi, tu poses juste le téléphone sur la table.'),
          ('🍕 Samedi soir = soirée jeux', _lead(name, 'qui sera le plus rapide ce soir ? Prouve-le !')),
        ], seed);

  /// Rappel « points à dépenser », seulement si un thème est à sa portée.
  static (String, String)? points(ReminderContext ctx, String name) {
    final theme = ctx.affordableThemeName?.trim() ?? '';
    if (theme.isEmpty || ctx.pointsBalance <= 0) return null;
    final emoji = ctx.affordableThemeEmoji?.trim() ?? '';
    final themeLabel = emoji.isEmpty ? '« $theme »' : '« $theme » $emoji';
    return (
      '🔓 ${ctx.pointsBalance} points qui dorment…',
      _lead(name, 'de quoi débloquer $themeLabel. Ça te tente ?'),
    );
  }

  static (String, String) middle(String name, int seed) => _pick([
        ('🥺 Tes thèmes s\'ennuient', 'Deux semaines sans partie… Une manche, ça prend 5 minutes !'),
        ('🧠 Petit défi ?', _lead(name, 'quiz express entre amis : qui sera le plus rapide ?')),
      ], seed);

  static (String, String) last(String name, int seed) => _pick([
        ('💛 On garde ta place', _lead(name, 'ça fait un mois ! Une partie t\'attend dès que tu veux.')),
        ('🃏 Les cartes t\'attendent', 'Un mois sans Touchly… On rattrape ça ce week-end ?'),
      ], seed);
}
