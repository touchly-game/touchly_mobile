import 'package:flutter/material.dart';
import 'package:touchly/core/models/game_mode.dart';
import 'package:touchly/core/widgets/bold_accent_text.dart';
import 'package:touchly/features/game_modes/data/game_mode_data.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/features/game_modes/data/game_mode_setup_data.dart';
import 'package:touchly/features/game_modes/widgets/game_mode_setup_visual.dart';
import 'package:touchly/core/theme/touchly_fonts.dart';
import 'package:touchly/core/widgets/touchly_ui.dart';

class GameModeDetailPage extends StatelessWidget {
  final GameMode mode;
  const GameModeDetailPage({super.key, required this.mode});

  /// Modes à combiner avec le Mode Équipe.
  static const _teamCompatible = [GameModeId.classic, GameModeId.pioche, GameModeId.demineur];

  void _openMode(BuildContext context, GameMode other) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => GameModeDetailPage(mode: other)));
  }

  @override
  Widget build(BuildContext context) {
    final setup = kGameModeSetups[mode.id];
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: TouchlyColors.backgroundGradient),
        child: SafeArea(
          child: ResponsiveWidth(
                maxWidth: TouchlyBreakpoints.content,
                child: Column(
            children: [
              _DetailHeader(mode: mode),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    if (mode.isClassic)
                      ...List.generate(
                        mode.steps.length,
                            (i) => Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: _StepCard(
                            step: mode.steps[i],
                            index: i + 1,
                            defaultAccent: mode.accent,
                            // Le schéma illustre directement l'étape "Mise en place".
                            extra: setup != null && mode.steps[i].title == kClassicSetupStepTitle
                                ? SetupImage(assetPath: setup.assetPath, heroTag: 'setup_${mode.id.name}')
                                : null,
                          ),
                        ),
                      )
                    else ...[
                      if (setup != null) ...[
                        GameModeSetupCard(
                          mode: mode,
                          setup: setup,
                          compatibleModes: mode.id == GameModeId.equipe
                              ? [for (final id in _teamCompatible) ...kGameModes.where((m) => m.id == id)]
                              : const [],
                          onOpenMode: (m) => _openMode(context, m),
                        ),
                        const SizedBox(height: 16),
                      ],
                      _SimpleRulesCard(mode: mode),
                    ],

                    const SizedBox(height: 8),
                    _TipsCard(),
                    const SizedBox(height: 16),
                    const _AppRibbon(),
                  ],
                ),
              ),
            ],
          ),
              ),
        ),
      ),
    );
  }
}

class _DetailHeader extends StatelessWidget {
  final GameMode mode;
  const _DetailHeader({required this.mode});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 20, 12),
      child: Hero(
        tag: 'game_mode_${mode.id}',
        child: Material(
          color: Colors.transparent,
          child: Row(
            children: [
              const Padding(padding: EdgeInsets.only(left: 8, right: 12), child: TouchlyBackButton()),
              Container(
                width: 44, height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: mode.accent.withOpacity(0.2),
                  border: Border.all(color: mode.accent.withOpacity(0.5), width: 1.5),
                ),
                child: Center(child: Text(mode.emoji, style: const TextStyle(fontSize: 22))),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(mode.name,
                        style: const TextStyle(fontFamily: TouchlyFonts.card, 
                            color: TouchlyColors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900, shadows: const [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
                    Text(mode.tagline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: TouchlyColors.textSub, fontSize: 12)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Mode Classique — carte d'étape (timeline)
// ─────────────────────────────────────────────
class _StepCard extends StatelessWidget {
  final GameModeStep step;
  final int index;
  final Color defaultAccent;

  /// Contenu ajouté sous l'étape (ex. : schéma de mise en place).
  final Widget? extra;
  const _StepCard({required this.step, required this.index, required this.defaultAccent, this.extra});

  Color get _accent => step.specialAccent ?? defaultAccent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _accent.withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(color: _accent.withOpacity(0.08), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _accent,
                  border: Border.all(color: TouchlyColors.ink, width: 2),
                  boxShadow: const [BoxShadow(color: TouchlyColors.ink, offset: Offset(0, 2.5))],
                ),
                child: Center(
                  child: Text('$index',
                      style: TextStyle(fontFamily: TouchlyFonts.display, color: TouchlyColors.onColor(_accent), fontSize: 18)),
                ),
              ),
              const SizedBox(width: 12),
              Text(step.emoji, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(step.title,
                    style: const TextStyle(
                        fontFamily: TouchlyFonts.card,
                        color: TouchlyColors.white, fontSize: 17, fontWeight: FontWeight.w800,
                        shadows: [Shadow(color: TouchlyColors.ink, offset: Offset(0, 2))])),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _buildBody(),
          if (extra != null) ...[
            const SizedBox(height: 8),
            extra!,
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (step.kind) {
      case StepKind.specs:
        return Row(
          children: step.specStats.map((s) {
            final parts = s.split('|');
            return Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: TouchlyColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withOpacity(0.28), width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 4))],
                ),
                child: Column(
                  children: [
                    Text(parts[0],
                        style: TextStyle(fontFamily: TouchlyFonts.card, 
                            color: _accent, fontSize: 20, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 3),
                    Text(parts[1].toUpperCase(),
                        style: TextStyle(
                            color: TouchlyColors.textSub.withOpacity(0.8),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8)),
                  ],
                ),
              ),
            );
          }).toList(),
        );

      case StepKind.paragraph:
        return BoldAccentText(
          text: step.paragraph ?? '',
          accentColor: _accent,
          baseStyle: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.5),
        );

      case StepKind.numberedList:
        return Column(
          children: step.numberedItems.asMap().entries.map((e) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22, height: 22,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _accent.withOpacity(0.18),
                      border: Border.all(color: _accent.withOpacity(0.5)),
                    ),
                    child: Center(
                      child: Text('${e.key + 1}',
                          style: TextStyle(
                              color: _accent, fontSize: 10.5, fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: BoldAccentText(
                      text: e.value,
                      accentColor: _accent,
                      baseStyle: const TextStyle(
                          color: TouchlyColors.textSub, fontSize: 13.5, height: 1.4),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        );

      case StepKind.chanceList:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (step.paragraph != null) ...[
              BoldAccentText(
                text: step.paragraph!,
                accentColor: _accent,
                baseStyle: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.4),
              ),
              const SizedBox(height: 12),
            ],
            ...step.chanceItems.map((item) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Color.lerp(TouchlyColors.surface, _accent, 0.3),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _accent, width: 2),
                boxShadow: [BoxShadow(color: Color.lerp(_accent, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  Text(item[0], style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: const TextStyle(
                            color: TouchlyColors.textSub, fontSize: 12.5, height: 1.4),
                        children: [
                          TextSpan(
                              text: '${item[1]} : ',
                              style: const TextStyle(
                                  color: TouchlyColors.white, fontWeight: FontWeight.w800)),
                          TextSpan(text: item[2]),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            )),
          ],
        );

      case StepKind.dangerBox:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (step.paragraph != null)
              BoldAccentText(
                text: step.paragraph!,
                accentColor: _accent,
                baseStyle: const TextStyle(color: TouchlyColors.textSub, fontSize: 13.5, height: 1.4),
              ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TouchlyColors.ink.withOpacity(0.55),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _accent, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (step.dangerBadge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: touchlySticker(color: _accent, radius: 8, borderWidth: 2, depth: 2),
                      child: Text(step.dangerBadge!,
                          style: TextStyle(
                              fontFamily: TouchlyFonts.display, color: TouchlyColors.onColor(_accent), fontSize: 12.5)),
                    ),
                  const SizedBox(height: 8),
                  BoldAccentText(
                    text: step.dangerBold ?? '',
                    accentColor: TouchlyColors.yellow,
                    baseStyle: const TextStyle(
                        color: TouchlyColors.white, fontSize: 13.5, fontWeight: FontWeight.w700, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

// ─────────────────────────────────────────────
//  Modes alternatifs — règles courtes
// ─────────────────────────────────────────────
class _SimpleRulesCard extends StatelessWidget {
  final GameMode mode;
  const _SimpleRulesCard({required this.mode});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(TouchlyColors.surface, mode.accent, 0.35)!, TouchlyColors.surface],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: mode.accent, width: 2),
        boxShadow: [BoxShadow(color: Color.lerp(mode.accent, TouchlyColors.ink, 0.5)!, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Text('📋', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 8),
            const Text('Règles',
                style: TextStyle(color: TouchlyColors.white, fontSize: 15, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 14),
          ...mode.simpleRules.map((rule) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 6, right: 10),
                  width: 8, height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: mode.accent,
                    border: Border.all(color: TouchlyColors.white.withOpacity(0.4)),
                  ),
                ),
                Expanded(
                  child: BoldAccentText(
                    text: rule,
                    accentColor: mode.accent,
                    baseStyle: const TextStyle(
                        color: TouchlyColors.white, fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Astuces & stratégies
// ─────────────────────────────────────────────
class _TipsCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(TouchlyColors.surface, TouchlyColors.yellow, 0.35)!, TouchlyColors.surface],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: TouchlyColors.yellow, width: 2),
        boxShadow: [BoxShadow(color: Color.lerp(TouchlyColors.yellow, TouchlyColors.ink, 0.5)!, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.lightbulb_rounded, color: TouchlyColors.yellow, size: 18),
            const SizedBox(width: 8),
            const Text('Astuces & stratégies',
                style: TextStyle(color: TouchlyColors.yellow, fontSize: 13, fontWeight: FontWeight.w900)),
          ]),
          const SizedBox(height: 14),
          ...kGameModesTips.map((tip) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tip.emoji, style: const TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(tip.text,
                      style: const TextStyle(
                          color: TouchlyColors.white, fontSize: 12.5, height: 1.4, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          )),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────
//  Ruban promo app
// ─────────────────────────────────────────────
class _AppRibbon extends StatelessWidget {
  const _AppRibbon();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: TouchlyColors.navy.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.smartphone_rounded, color: TouchlyColors.textSub, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: BoldAccentText(
              text: kGameModesRibbonText,
              accentColor: TouchlyColors.yellow,
              baseStyle: const TextStyle(color: TouchlyColors.textSub, fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}