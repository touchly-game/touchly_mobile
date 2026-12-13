import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

/// « Signaler un problème » : le message arrive dans Supabase
/// (Table Editor → problem_reports), avec le type d'appareil.
Future<void> showProblemReportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _ProblemReportSheet(),
  );
}

class _Category {
  final String id;
  final String label;
  final IconData icon;
  const _Category(this.id, this.label, this.icon);
}

const _categories = [
  _Category('bug', 'Bug / plantage', Icons.bug_report_outlined),
  _Category('question', 'Question ou réponse fausse', Icons.quiz_outlined),
  _Category('achat', 'Achat / points', Icons.bolt_rounded),
  _Category('compte', 'Mon compte', Icons.person_outline_rounded),
  _Category('autre', 'Autre', Icons.more_horiz_rounded),
];

class _ProblemReportSheet extends StatefulWidget {
  const _ProblemReportSheet();

  @override
  State<_ProblemReportSheet> createState() => _ProblemReportSheetState();
}

class _ProblemReportSheetState extends State<_ProblemReportSheet> {
  final _message = TextEditingController();
  final _email = TextEditingController();
  String _category = 'bug';
  bool _sending = false;
  String? _error;

  String? get _accountEmail => Supabase.instance.client.auth.currentUser?.email;

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  String get _platform {
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return 'other';
  }

  Future<void> _send() async {
    final msg = _message.text.trim();
    if (msg.length < 5) {
      setState(() => _error = 'Décris le problème en quelques mots.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.rpc('submit_problem_report', params: {
        'p_category': _category,
        'p_message': msg,
        'p_email': _accountEmail ?? (_email.text.trim().isEmpty ? null : _email.text.trim()),
        'p_platform': _platform,
        'p_os_version': Platform.operatingSystemVersion,
      });
      if (!mounted) return;
      Navigator.pop(context);
      showTouchlySnack(context, 'Merci ! Ton signalement a bien été envoyé à l\'équipe.');
    } catch (e) {
      final m = e.toString();
      setState(() {
        _sending = false;
        _error = m.contains('too_many_reports')
            ? 'Tu as déjà envoyé plusieurs signalements. Réessaie un peu plus tard.'
            : m.contains('invalid_email')
                ? 'Adresse e-mail invalide.'
                : 'Envoi impossible. Vérifie ta connexion et réessaie.';
      });
    }
  }

  InputDecoration _field(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: TouchlyColors.ink.withOpacity(0.45)),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: TouchlyColors.ink, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: TouchlyColors.ink, width: 2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: TouchlyColors.brandYellowDeep, width: 2.5),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final account = _accountEmail;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(color: Colors.white38, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 14),
            const Text('Signaler un problème',
                style: TextStyle(
                  fontFamily: TouchlyFonts.card,
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))],
                )),
            const SizedBox(height: 4),
            const Text('Ton message arrive directement à l\'équipe Touchly.',
                style: TextStyle(color: TouchlyColors.textSub, fontSize: 13.5)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in _categories)
                Pressable(
                  onTap: () => setState(() => _category = c.id),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: touchlySticker(
                      color: _category == c.id ? TouchlyColors.yellow : Colors.white,
                      radius: 14,
                      borderWidth: 2,
                      depth: 2.5,
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(c.icon, size: 17, color: TouchlyColors.ink),
                      const SizedBox(width: 6),
                      Text(c.label,
                          style: const TextStyle(color: TouchlyColors.ink, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            TextField(
              controller: _message,
              minLines: 4,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              style: const TextStyle(color: TouchlyColors.ink, fontSize: 15),
              cursorColor: TouchlyColors.ink,
              decoration: _field(_category == 'question'
                  ? 'Quelle question ? Quel thème ? Qu\'est-ce qui est faux ?'
                  : 'Que s\'est-il passé ? Sur quel écran ?'),
            ),
            const SizedBox(height: 6),
            if (account == null) ...[
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: TouchlyColors.ink, fontSize: 15),
                cursorColor: TouchlyColors.ink,
                decoration: _field('Ton e-mail, pour te répondre (facultatif)'),
              ),
              const SizedBox(height: 10),
            ],
            Text(
              account != null
                  ? 'Réponse à : $account · type d\'appareil et version du système joints.'
                  : 'Type d\'appareil et version du système joints au message.',
              style: TextStyle(color: TouchlyColors.textSub.withOpacity(0.85), fontSize: 12),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFFFF7A66), fontSize: 13.5, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 16),
            StickerButton(
              label: _sending ? 'Envoi…' : 'Envoyer',
              icon: Icons.send_rounded,
              onTap: _sending ? null : _send,
            ),
          ]),
        ),
      ),
    );
  }
}
