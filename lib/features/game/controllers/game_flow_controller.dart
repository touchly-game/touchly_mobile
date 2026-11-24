import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

// ─────────────────────────────────────────────
//  GameFlowState — états de la machine
// ─────────────────────────────────────────────
enum GameFlowState {
  idle,
  readingQuestion,
  countdown,
  answering,
  timeUp,
  revealing,
}

// ─────────────────────────────────────────────
//  GameFlowController
//  Gère la voix (TTS), le compte à rebours et le timer de réponse.
//
//  Chaque question démarre un nouveau "flux" identifié par [_flowId].
//  Toute étape asynchrone vérifie qu'elle appartient encore au flux
//  courant avant d'agir : passer la lecture, révéler la réponse ou
//  changer de question annule proprement l'enchaînement précédent
//  (auparavant, "Passer" relançait le compte à rebours 20 s plus tard).
// ─────────────────────────────────────────────
class GameFlowController extends ChangeNotifier {
  static const int answerDurationSeconds = 15;

  final FlutterTts _tts = FlutterTts();
  late final Future<void> _ready;

  GameFlowState _state = GameFlowState.idle;
  GameFlowState get state => _state;

  int? _countdownValue; // 3, 2, 1, 0 (0 = "GO !")
  int? get countdownValue => _countdownValue;

  int _secondsLeft = answerDurationSeconds;
  int get secondsLeft => _secondsLeft;
  double get answerProgress => _secondsLeft / answerDurationSeconds;

  bool _ttsAvailable = true;
  bool get ttsAvailable => _ttsAvailable;

  Timer? _answerTimer;
  Completer<void>? _speechDone;
  int _flowId = 0;
  bool _disposed = false;

  GameFlowController() {
    _ready = _initTts();
  }

  bool _isCurrent(int id) => !_disposed && id == _flowId;

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('fr-FR');
      await _tts.setSpeechRate(0.48);
      await _tts.setPitch(1.0);
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);

      _tts.setCompletionHandler(_completeSpeech);
      _tts.setCancelHandler(_completeSpeech);
      _tts.setErrorHandler((dynamic msg) {
        debugPrint('TTS error: $msg');
        _completeSpeech();
      });

      try {
        final voices = await _tts.getVoices;
        if (voices is List) {
          for (final v in voices) {
            if (v is Map && (v['locale']?.toString().startsWith('fr') ?? false)) {
              await _tts.setVoice({
                'name': v['name'].toString(),
                'locale': v['locale'].toString(),
              });
              break;
            }
          }
        }
      } catch (_) {
        // Voix par défaut conservée.
      }
    } catch (e) {
      debugPrint('TTS init failed: $e');
      _ttsAvailable = false;
    }
  }

  void _completeSpeech() {
    final c = _speechDone;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> _speakAndWait(String text) async {
    if (!_ttsAvailable) return;
    final done = Completer<void>();
    _speechDone = done;
    try {
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak failed: $e');
      _completeSpeech();
    }
    await done.future.timeout(const Duration(seconds: 25), onTimeout: () {});
  }

  /// Lit une phrase sans bloquer le déroulé (annonces, mode Apéro…).
  void announce(String text) {
    if (_ttsAvailable && !_disposed) {
      unawaited(_tts.speak(text).catchError((_) => null));
    }
  }

  // ── Démarre le flux complet pour une question ────
  Future<void> startQuestionFlow(String questionText) async {
    final id = ++_flowId;
    _cancelTimers();
    _countdownValue = null;
    _secondsLeft = answerDurationSeconds;
    _setState(GameFlowState.readingQuestion);

    await _ready;
    if (!_isCurrent(id)) return;

    if (_ttsAvailable) {
      await _speakAndWait(questionText);
    } else {
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (!_isCurrent(id)) return;

    await _runCountdown(id);
  }

  // ── Compte à rebours 3-2-1-GO ──────────────────
  Future<void> _runCountdown(int id) async {
    _setState(GameFlowState.countdown);

    for (final value in [3, 2, 1, 0]) {
      if (!_isCurrent(id)) return;
      _countdownValue = value;
      notifyListeners();
      announce(value == 0 ? 'Go !' : '$value');
      await Future<void>.delayed(const Duration(milliseconds: 750));
    }

    if (!_isCurrent(id)) return;
    _countdownValue = null;
    _startAnswerTimer(id);
  }

  // ── Timer de réponse ────────────────────────────
  void _startAnswerTimer(int id) {
    _answerTimer?.cancel();
    _secondsLeft = answerDurationSeconds;
    _setState(GameFlowState.answering);

    _answerTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isCurrent(id)) {
        timer.cancel();
        return;
      }
      _secondsLeft--;
      if (_secondsLeft > 0) {
        notifyListeners();
        return;
      }
      timer.cancel();
      _secondsLeft = 0;
      _setState(GameFlowState.timeUp);
      // Petite pause pour laisser voir "Temps écoulé" avant la révélation.
      Future<void>.delayed(const Duration(milliseconds: 600), () {
        if (_isCurrent(id) && _state == GameFlowState.timeUp) {
          _setState(GameFlowState.revealing);
        }
      });
    });
  }

  // ── Le maître du jeu peut révéler avant la fin du timer ──
  void revealNow() {
    if (_state == GameFlowState.revealing || _state == GameFlowState.idle) return;
    _flowId++;
    _cancelTimers();
    _stopSpeech();
    _countdownValue = null;
    _setState(GameFlowState.revealing);
  }

  // ── Passe la lecture / le compte à rebours ──
  void skipToAnswering() {
    if (_state != GameFlowState.readingQuestion && _state != GameFlowState.countdown) return;
    final id = ++_flowId;
    _cancelTimers();
    _stopSpeech();
    _countdownValue = null;
    _startAnswerTimer(id);
  }

  /// Arrête tout (fin de partie, sortie de l'écran).
  void stop() {
    _flowId++;
    _cancelTimers();
    _stopSpeech();
    _countdownValue = null;
    _setState(GameFlowState.idle);
  }

  void _stopSpeech() {
    _completeSpeech();
    unawaited(_tts.stop().catchError((_) => null));
  }

  void _cancelTimers() {
    _answerTimer?.cancel();
    _answerTimer = null;
  }

  void _setState(GameFlowState newState) {
    if (_disposed) return;
    _state = newState;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _flowId++;
    _cancelTimers();
    _completeSpeech();
    unawaited(_tts.stop().catchError((_) => null));
    super.dispose();
  }
}
