import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/notifications/notification_prefs.dart';
import 'package:touchly/core/notifications/notification_service.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

const _ink = TouchlyColors.ink;

// ─────────────────────────────────────────────
//  Proposition d'activer les notifications (avant la demande du système).
//  Apple exige un accord explicite pour les notifications promotionnelles :
//  le texte dit clairement ce que le joueur recevra.
// ─────────────────────────────────────────────

/// Affiche la proposition si c'est le bon moment. Renvoie true si le
/// joueur a activé les notifications.
Future<bool> maybeOfferNotifications(BuildContext context, {bool force = false}) async {
  final service = NotificationService.instance;
  if (!force && !await service.shouldOffer()) return false;
  if (!context.mounted) return false;
  if (ModalRoute.of(context)?.isCurrent != true) return false;
  final yes = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _OfferDialog(),
  );
  if (yes == true) {
    final ok = await service.optIn();
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Pas de souci ! Tu pourras les activer dans Règles & paramètres.'),
      ));
    }
    return ok;
  }
  await service.declineForNow();
  return false;
}

class _OfferDialog extends StatelessWidget {
  const _OfferDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 26),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: const [BoxShadow(color: _ink, offset: Offset(0, 7))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: CustomPaint(
              painter: const RaysPainter(
                base: TouchlyColors.brandYellow,
                light: Color(0xFFFDE46B),
                dark: TouchlyColors.brandYellowDeep,
                center: Offset(0.5, 0.25),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const StickerBadge(
                    label: 'NOTIFICATIONS',
                    icon: Icons.notifications_active_rounded,
                    fontSize: 13,
                    angle: -0.05,
                  ),
                  const SizedBox(height: 10),
                  const _RingingBell(),
                  StrokeText(
                    'Ne rate aucune partie !',
                    strokeColor: Colors.white,
                    strokeWidth: 6,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: TouchlyFonts.display, fontSize: 28, color: _ink, height: 1.05),
                  ),
                  const SizedBox(height: 14),
                  const _Perk(emoji: '🏆', text: 'Ton championnat t\'attend ? On te fait signe.'),
                  const _Perk(emoji: '🆕', text: 'Les nouveaux thèmes et les annonces Touchly dès leur sortie.'),
                  const _Perk(emoji: '🍹', text: 'Un petit rappel pour rejouer de temps en temps, jamais plus d\'un par jour.'),
                  const SizedBox(height: 6),
                  Text(
                    'Tu choisis ce que tu reçois dans Règles & paramètres.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _ink.withOpacity(0.7), fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  StickerButton(
                    label: 'Oui, préviens-moi !',
                    icon: Icons.notifications_rounded,
                    color: _ink,
                    textColor: TouchlyColors.yellow,
                    onTap: () => Navigator.pop(context, true),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: Text(
                      'Pas maintenant',
                      style: TextStyle(color: _ink.withOpacity(0.75), fontWeight: FontWeight.w800, fontSize: 14.5),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cloche qui sonne doucement (respecte « réduire les animations »).
class _RingingBell extends StatefulWidget {
  const _RingingBell();

  @override
  State<_RingingBell> createState() => _RingingBellState();
}

class _RingingBellState extends State<_RingingBell> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (_, child) {
        // Deux petits coups de cloche, puis une pause.
        final t = _c.value;
        final angle = t < 0.4 ? 0.28 * (1 - t / 0.4) * _wave(t * 5) : 0.0;
        return Transform.rotate(angle: angle, alignment: Alignment.topCenter, child: child);
      },
      child: const Text('🔔', style: TextStyle(fontSize: 54)),
    );
  }

  static double _wave(double x) {
    final f = x - x.floorToDouble();
    return f < 0.5 ? (f * 4 - 1) : (3 - f * 4);
  }
}

class _Perk extends StatelessWidget {
  final String emoji;
  final String text;
  const _Perk({required this.emoji, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: touchlyGlass(radius: 14, opacity: 0.24, borderWidth: 2, border: _ink.withOpacity(0.55)),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: _ink, fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700),
            ),
          ),
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Règles & paramètres : un interrupteur par type de notification
// ─────────────────────────────────────────────
class NotificationSettingsCard extends StatefulWidget {
  const NotificationSettingsCard({super.key});

  @override
  State<NotificationSettingsCard> createState() => _NotificationSettingsCardState();
}

class _NotificationSettingsCardState extends State<NotificationSettingsCard> with WidgetsBindingObserver {
  final _service = NotificationService.instance;
  NotificationPrefs _prefs = const NotificationPrefs();
  NotificationPermission _permission = NotificationPermission.notAsked;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Retour depuis les réglages du téléphone : on relit l'autorisation.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load(refresh: true);
  }

  Future<void> _load({bool refresh = false}) async {
    final p = await _service.prefs();
    final perm = await _service.permission();
    if (refresh) await _service.refresh();
    if (!mounted) return;
    setState(() {
      _prefs = p;
      _permission = perm;
      _loaded = true;
    });
  }

  bool get _blocked => _permission == NotificationPermission.denied;

  Future<void> _toggle(NotificationPrefs next, bool turningOn) async {
    HapticFeedback.selectionClick();
    if (turningOn && _permission != NotificationPermission.granted) {
      if (_blocked) {
        await _service.openSystemSettings();
        return;
      }
      final ok = await _service.requestPermission();
      final perm = await _service.permission();
      if (!mounted) return;
      setState(() => _permission = perm);
      if (!ok) return;
    }
    setState(() => _prefs = next);
    await _service.savePrefs(next);
  }

  @override
  Widget build(BuildContext context) {
    final on = _permission == NotificationPermission.granted;
    return Container(
      decoration: touchlyGlass(radius: 22),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Column(children: [
          if (_loaded && _blocked) _BlockedBanner(onOpen: _service.openSystemSettings),
          _SwitchTile(
            icon: Icons.auto_awesome_rounded,
            accent: TouchlyColors.brandYellow,
            label: 'Nouveautés',
            hint: 'Nouveaux thèmes et annonces',
            value: on && _prefs.news,
            onChanged: (v) => _toggle(_prefs.copyWith(news: v), v),
          ),
          const _Divider(),
          _SwitchTile(
            icon: Icons.emoji_events_rounded,
            accent: TouchlyColors.cardBlue,
            label: 'Championnat en cours',
            hint: 'Quand la prochaine manche vous attend',
            value: on && _prefs.championship,
            onChanged: (v) => _toggle(_prefs.copyWith(championship: v), v),
          ),
          const _Divider(),
          _SwitchTile(
            icon: Icons.local_bar_rounded,
            accent: TouchlyColors.cardGreen,
            label: 'Rappels pour rejouer',
            hint: 'De temps en temps, jamais plus d\'un par jour',
            value: on && _prefs.comeback,
            onChanged: (v) => _toggle(_prefs.copyWith(comeback: v), v),
          ),
        ]),
      ),
    );
  }
}

class _BlockedBanner extends StatelessWidget {
  final VoidCallback onOpen;
  const _BlockedBanner({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: TouchlyColors.brandYellow.withOpacity(0.92),
      padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
      child: Row(children: [
        const Text('🔕', style: TextStyle(fontSize: 20)),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Les notifications de Touchly sont coupées sur ton téléphone.',
            style: TextStyle(color: _ink, fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w700),
          ),
        ),
        TextButton(
          onPressed: onOpen,
          child: const Text('Activer', style: TextStyle(color: _ink, fontWeight: FontWeight.w900)),
        ),
      ]),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(color: Colors.white.withOpacity(0.14), thickness: 1.5, height: 2, indent: 70, endIndent: 16);
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String label;
  final String hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.icon,
    required this.accent,
    required this.label,
    required this.hint,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 10, 11),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: touchlySticker(color: accent, radius: 12, borderWidth: 2, depth: 2.5),
              child: Icon(icon, color: TouchlyColors.onColor(accent), size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(color: TouchlyColors.white, fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ]),
            ),
            Switch.adaptive(
              value: value,
              onChanged: onChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: TouchlyColors.cardGreen,
            ),
          ]),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  🧪 Panneau de test — affiché seulement avec « flutter run »
//  (kDebugMode), jamais dans la version publiée sur les stores.
// ─────────────────────────────────────────────
class NotificationDebugPanel extends StatefulWidget {
  const NotificationDebugPanel({super.key});

  @override
  State<NotificationDebugPanel> createState() => _NotificationDebugPanelState();
}

class _NotificationDebugPanelState extends State<NotificationDebugPanel> {
  final _service = NotificationService.instance;
  String _status = '…';

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  Future<void> _refreshStatus() async {
    final perm = await _service.permission();
    final pending = await _service.debugPendingCount();
    if (!mounted) return;
    setState(() {
      _status = 'Firebase : ${_service.debugFirebaseReady ? 'OK ✅' : 'non configuré ❌'}\n'
          'Autorisation : ${switch (perm) {
            NotificationPermission.granted => 'accordée ✅',
            NotificationPermission.notAsked => 'pas encore demandée',
            NotificationPermission.denied => 'refusée ❌',
          }}\n'
          'Notifications en attente dans le téléphone : $pending';
    });
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _showPlanned() async {
    final list = await _service.debugPlannedReminders();
    if (!mounted) return;
    String two(int n) => n.toString().padLeft(2, '0');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rappels prévus'),
        content: SizedBox(
          width: double.maxFinite,
          child: list.isEmpty
              ? const Text('Aucun : active « Championnat » ou « Rappels pour rejouer », '
                  'puis reviens sur l\'accueil.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final r in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          '${two(r.at.day)}/${two(r.at.month)} à ${two(r.at.hour)}h${two(r.at.minute)} → ${r.route}\n'
                          '${r.title}\n${r.body}',
                          style: const TextStyle(fontSize: 13, height: 1.3),
                        ),
                      ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: touchlySticker(color: const Color(0xFFFFF4D6), radius: 18, borderWidth: 2, depth: 3),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('🧪 Mode test (visible seulement avec flutter run)',
            style: TextStyle(color: _ink, fontSize: 14, fontWeight: FontWeight.w900)),
        const SizedBox(height: 6),
        Text(_status, style: TextStyle(color: _ink.withOpacity(0.75), fontSize: 12.5, height: 1.35)),
        const SizedBox(height: 10),
        _DebugButton('1. Afficher la fenêtre « Ne rate aucune partie ! »', () async {
          await maybeOfferNotifications(context, force: true);
          await _refreshStatus();
        }),
        _DebugButton('2. Notification tout de suite', () async {
          final ok = await _service.debugShowNow();
          _say(ok ? 'Envoyée : regarde en haut de l\'écran.' : 'Active d\'abord les notifications (bouton 1).');
        }),
        _DebugButton('3. Tous les rappels en accéléré (1 toutes les 20 s)', () async {
          final n = await _service.debugScheduleFast();
          await _refreshStatus();
          _say(n == 0
              ? 'Active d\'abord les notifications (bouton 1).'
              : '$n rappels programmés. Ferme l\'appli et attends : touche-en un pour tester l\'ouverture.');
        }),
        _DebugButton('4. Voir les vrais rappels prévus (dates)', _showPlanned),
        _DebugButton('5. Tout remettre à zéro', () async {
          await _service.debugResetOffer();
          await _refreshStatus();
          _say('Remis à zéro : interrupteurs coupés, la fenêtre pourra réapparaître.');
        }),
      ]),
    );
  }
}

class _DebugButton extends StatelessWidget {
  final String label;
  final Future<void> Function() onTap;
  const _DebugButton(this.label, this.onTap);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: _ink,
          side: const BorderSide(color: _ink, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          alignment: Alignment.centerLeft,
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5)),
      ),
    );
  }
}
