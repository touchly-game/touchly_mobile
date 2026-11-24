/// Solde de points et droits d'extension de l'utilisateur (RPC `get_wallet`).
class Wallet {
  /// Points dépensables.
  final int balance;

  /// Total de points gagnés depuis l'inscription.
  final int lifetime;

  /// Extensions de questions encore débloquables
  /// (1 par thème débloqué, hors thèmes offerts).
  final int extensionCredits;

  /// Thèmes débloqués (hors thèmes offerts).
  final int themesUnlocked;

  const Wallet({
    required this.balance,
    required this.lifetime,
    required this.extensionCredits,
    required this.themesUnlocked,
  });

  static const empty = Wallet(balance: 0, lifetime: 0, extensionCredits: 0, themesUnlocked: 0);

  factory Wallet.fromMap(Map<String, dynamic> m) => Wallet(
        balance: (m['balance'] as num?)?.toInt() ?? 0,
        lifetime: (m['lifetime'] as num?)?.toInt() ?? 0,
        extensionCredits: (m['extension_credits'] as num?)?.toInt() ?? 0,
        themesUnlocked: (m['themes_unlocked'] as num?)?.toInt() ?? 0,
      );

  Wallet copyWith({int? balance, int? extensionCredits}) => Wallet(
        balance: balance ?? this.balance,
        lifetime: lifetime,
        extensionCredits: extensionCredits ?? this.extensionCredits,
        themesUnlocked: themesUnlocked,
      );
}
