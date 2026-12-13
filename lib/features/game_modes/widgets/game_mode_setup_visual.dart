import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:touchly/core/models/game_mode.dart';
import 'package:touchly/core/theme/touchly_colors.dart';
import 'package:touchly/features/game_modes/data/game_mode_setup_data.dart';

/// Carte "Mise en place" : le schéma physique du mode, en tête de page.
class GameModeSetupCard extends StatelessWidget {
  final GameMode mode;
  final GameModeSetup setup;

  /// Modes à choisir en Mode Équipe (ouvre leur page de présentation).
  final List<GameMode> compatibleModes;
  final ValueChanged<GameMode>? onOpenMode;

  const GameModeSetupCard({
    super.key,
    required this.mode,
    required this.setup,
    this.compatibleModes = const [],
    this.onOpenMode,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.07),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: mode.accent.withOpacity(0.35)),
        boxShadow: [BoxShadow(color: mode.accent.withOpacity(0.10), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: mode.accent.withOpacity(0.18),
              border: Border.all(color: mode.accent.withOpacity(0.5)),
            ),
            child: const Center(child: Text('🧩', style: TextStyle(fontSize: 16))),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text('Mise en place',
                style: TextStyle(color: TouchlyColors.white, fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 14),
        SetupImage(assetPath: setup.assetPath, heroTag: 'setup_${mode.id.name}', caption: setup.caption),
        if (setup.caption != null) ...[
          const SizedBox(height: 12),
          Text(setup.caption!,
              style: const TextStyle(color: TouchlyColors.textSub, fontSize: 12.5, height: 1.45, fontWeight: FontWeight.w600)),
        ],
        if (compatibleModes.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text('CHOISISSEZ VOTRE MODE',
              style: TextStyle(color: TouchlyColors.textSub, fontSize: 10.5, fontWeight: FontWeight.w900, letterSpacing: 1.1)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in compatibleModes)
              _ModeChip(mode: m, onTap: onOpenMode == null ? null : () => onOpenMode!(m)),
          ]),
        ],
      ]),
    );
  }
}

/// Schéma de mise en place (image fournie) : fond clair façon notice,
/// hauteur adaptée à l'écran, et plein écran zoomable au toucher.
class SetupImage extends StatelessWidget {
  final String assetPath;
  final String heroTag;
  final String? caption;
  const SetupImage({super.key, required this.assetPath, required this.heroTag, this.caption});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.of(context).size;
    final maxH = math.min(screen.height * 0.45, 460.0);
    final dpr = MediaQuery.of(context).devicePixelRatio;

    return LayoutBuilder(builder: (context, c) {
      final cacheWidth = (c.maxWidth * dpr).round().clamp(320, 2048);
      return Image.asset(
        assetPath,
        cacheWidth: cacheWidth,
        fit: BoxFit.contain,
        semanticLabel: 'Schéma de mise en place',
        frameBuilder: (context, image, frame, wasSyncLoaded) {
          if (frame == null && !wasSyncLoaded) {
            return Container(
              height: maxH * 0.6,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.06),
                borderRadius: BorderRadius.circular(18),
              ),
            );
          }
          return GestureDetector(
            onTap: () => _openViewer(context),
            child: Hero(
              tag: heroTag,
              child: _SetupSurface(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: maxH),
                  // La pile prend la taille de l'image (proportions conservées).
                  child: Stack(children: [
                    image,
                    const Positioned(right: 6, bottom: 6, child: _ZoomHint()),
                  ]),
                ),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stack) {
          // Image absente : rien n'est affiché en production (la page reste
          // complète) ; un rappel apparaît uniquement en développement.
          if (!kDebugMode) return const SizedBox.shrink();
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Color.lerp(TouchlyColors.surface, TouchlyColors.warn, 0.3),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: TouchlyColors.warn, width: 2),
              boxShadow: [BoxShadow(color: Color.lerp(TouchlyColors.warn, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
            ),
            child: Text('Image manquante : $assetPath',
                style: const TextStyle(color: TouchlyColors.white, fontSize: 12)),
          );
        },
      );
    });
  }

  void _openViewer(BuildContext context) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black.withOpacity(0.88),
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => _SetupImageViewer(assetPath: assetPath, heroTag: heroTag, caption: caption),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
    ));
  }
}

/// Fond clair arrondi, pour que le schéma reste lisible sur le bleu de l'app.
class _SetupSurface extends StatelessWidget {
  final Widget child;
  const _SetupSurface({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F8FC),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.25), blurRadius: 16, offset: const Offset(0, 6))],
        ),
        child: ClipRRect(borderRadius: BorderRadius.circular(12), child: child),
      );
}

class _ZoomHint extends StatelessWidget {
  const _ZoomHint();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: TouchlyColors.navy.withOpacity(0.85),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.zoom_out_map_rounded, color: TouchlyColors.yellow, size: 13),
          SizedBox(width: 5),
          Text('Agrandir', style: TextStyle(color: TouchlyColors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
        ]),
      );
}

/// Plein écran : pincer pour zoomer sur le schéma.
class _SetupImageViewer extends StatelessWidget {
  final String assetPath;
  final String heroTag;
  final String? caption;
  const _SetupImageViewer({required this.assetPath, required this.heroTag, this.caption});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              behavior: HitTestBehavior.opaque,
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 56, 12, 56),
                    child: Hero(
                      tag: heroTag,
                      child: _SetupSurface(child: Image.asset(assetPath, fit: BoxFit.contain)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: IconButton(
              onPressed: () => Navigator.pop(context),
              style: IconButton.styleFrom(backgroundColor: Colors.white.withOpacity(0.12)),
              icon: const Icon(Icons.close_rounded, color: Colors.white),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 14,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (caption != null) ...[
                Text(caption!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.4, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
              ],
              Text(
                'Pince pour zoomer · touche pour fermer',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final GameMode mode;
  final VoidCallback? onTap;
  const _ModeChip({required this.mode, this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Color.lerp(TouchlyColors.surface, mode.accent, 0.3),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: mode.accent, width: 2),
            boxShadow: [BoxShadow(color: Color.lerp(mode.accent, TouchlyColors.ink, 0.55)!, offset: const Offset(0, 4))],
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(mode.emoji, style: const TextStyle(fontSize: 14)),
            const SizedBox(width: 6),
            Text(mode.name.replaceFirst('Mode ', ''),
                style: const TextStyle(color: TouchlyColors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 16, color: TouchlyColors.white.withOpacity(0.7)),
            ],
          ]),
        ),
      );
}
