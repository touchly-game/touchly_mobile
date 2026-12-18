import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:touchly/core/models/question.dart';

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
//  Ce que la voix doit lire pour une question
// ─────────────────────────────────────────────
class SpokenQuestion {
  final String question;
  final List<String> answers; // A, B, C
  final String correctLetter;
  final String? anecdote;

  const SpokenQuestion({
    required this.question,
    required this.answers,
    required this.correctLetter,
    this.anecdote,
  });

  factory SpokenQuestion.fromQuestion(Question q) => SpokenQuestion(
        question: q.questionText,
        answers: [q.answerA, q.answerB, q.answerC],
        correctLetter: q.correctAnswer,
        anecdote: q.anecdote,
      );

  String get correctText {
    switch (correctLetter) {
      case 'A':
        return answers[0];
      case 'B':
        return answers[1];
      default:
        return answers[2];
    }
  }
}

// ─────────────────────────────────────────────
//  GameFlowController
//  Gère la voix (TTS), le signal de départ et le temps de réponse.
//
//  Déroulé d'une question (partie normale ET démo) :
//    1. la voix lit la question (seule la question est à l'écran) ;
//    2. puis les réponses A, B et C, chacune apparaissant au moment où
//       la voix la lit (A et B seulement pour un Vrai / Faux) ;
//    3. compte à rebours « 3, 2, 1, Go ! » ;
//    4. 10 secondes pour taper la bonne carte ;
//    5. « Temps écoulé » : la bonne réponse ne s'affiche que lorsque le
//       maître du jeu appuie sur le bouton ([revealNow]) ; la voix la lit
//       alors (l'anecdote est seulement affichée).
//
//
//  Chaque question démarre un nouveau "flux" identifié par [_flowId].
//  Toute étape asynchrone vérifie qu'elle appartient encore au flux
//  courant avant d'agir : passer la lecture, révéler la réponse ou
//  changer de question annule proprement l'enchaînement précédent.
// ─────────────────────────────────────────────
class GameFlowController extends ChangeNotifier {
  static const int answerDurationSeconds = 10;
  static const _letters = ['A', 'B', 'C'];

  final FlutterTts _tts = FlutterTts();
  late final Future<void> _ready;

  GameFlowState _state = GameFlowState.idle;
  GameFlowState get state => _state;

  int? _countdownValue; // 3, 2, 1, puis 0 = "GO !"
  int? get countdownValue => _countdownValue;

  /// Ce que la voix lit : -1 = la question, 0 / 1 / 2 = réponse A / B / C.
  int? _readingIndex;
  int? get readingIndex => _readingIndex;

  /// Nombre de réponses déjà annoncées par la voix : elles apparaissent
  /// une par une sur la carte. Toutes sont visibles après la lecture.
  int get answersShown => switch (_state) {
        GameFlowState.idle => 0,
        GameFlowState.readingQuestion => ((_readingIndex ?? -1) + 1).clamp(0, 3),
        _ => 3,
      };

  SpokenQuestion? _current;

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
  Future<void> startQuestionFlow(SpokenQuestion q) async {
    final id = ++_flowId;
    _current = q;
    _cancelTimers();
    _stopSpeech();
    _countdownValue = null;
    _secondsLeft = answerDurationSeconds;
    _readingIndex = -1;
    _setState(GameFlowState.readingQuestion);

    await _ready;
    await _settle(); // l'annonce précédente est bien coupée
    if (!_isCurrent(id)) return;

    // 1. La question
    if (_ttsAvailable) {
      await _speakAndWait(q.question);
    } else {
      await Future<void>.delayed(const Duration(seconds: 3));
    }
    if (!_isCurrent(id)) return;

    // 2. Les réponses, une par une (la carte lue s'anime à l'écran)
    for (var i = 0; i < 3; i++) {
      // Questions Vrai / Faux : pas de réponse C, donc rien à lire.
      if (i >= q.answers.length || q.answers[i].trim().isEmpty) continue;
      _readingIndex = i;
      notifyListeners();
      if (_ttsAvailable) {
        await _speakAndWait('Réponse ${_letters[i]} : ${q.answers[i]}.');
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 1100));
      }
      if (!_isCurrent(id)) return;
    }

    // 3. « 3, 2, 1, Go ! »
    await _runCountdown(id);
  }

  // ── Compte à rebours 3-2-1-GO ──────────────────
  Future<void> _runCountdown(int id, {bool afterStop = false}) async {
    _readingIndex = null;
    _setState(GameFlowState.countdown);
    if (afterStop) await _settle();
    for (final value in [3, 2, 1, 0]) {
      if (!_isCurrent(id)) return;
      _countdownValue = value;
      notifyListeners();
      announce(value == 0 ? 'Go !' : '$value');
      await Future<void>.delayed(const Duration(milliseconds: 750));
    }
    if (!_isCurrent(id)) return;
    _countdownValue = null;
    // 4. 10 secondes pour répondre
    _startAnswerTimer(id);
  }

  // ── Timer de réponse ────────────────────────────
  void _startAnswerTimer(int id) {
    _answerTimer?.cancel();
    _readingIndex = null;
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
      // « Temps écoulé » : on attend que le maître du jeu révèle la réponse.
      _setState(GameFlowState.timeUp);
    });
  }

  // ── 5. Révélation : la voix annonce la bonne réponse. L'anecdote
  //       s'affiche à l'écran mais n'est pas lue : les joueurs la lisent
  //       tranquillement. ──
  Future<void> _reveal(int id, {bool afterStop = false}) async {
    _readingIndex = null;
    _countdownValue = null;
    _setState(GameFlowState.revealing);
    final q = _current;
    if (q == null || !_ttsAvailable) return;
    if (afterStop) await _settle();
    if (!_isCurrent(id)) return;
    await _speakAndWait('La bonne réponse est la réponse ${q.correctLetter} : ${q.correctText} !');
  }

  // ── Le maître du jeu révèle la réponse (bouton), avant ou après la
  //    fin du temps de réponse ──
  void revealNow() {
    if (_state == GameFlowState.revealing || _state == GameFlowState.idle) return;
    final id = ++_flowId;
    _cancelTimers();
    _stopSpeech();
    _reveal(id, afterStop: true);
  }

  /// La question peut être relue tant que la réponse n'est pas révélée
  /// (par exemple quand un joueur a lancé sa main avant le GO).
  bool get canReplayQuestion =>
      _current != null &&
      (_state == GameFlowState.readingQuestion ||
          _state == GameFlowState.countdown ||
          _state == GameFlowState.answering ||
          _state == GameFlowState.timeUp);

  // ── Relit la question depuis le début : la question, les réponses une
  //    par une, puis « 3, 2, 1, Go ! » et un nouveau temps de réponse ──
  void replayQuestion() {
    final q = _current;
    if (q == null || !canReplayQuestion) return;
    unawaited(startQuestionFlow(q));
  }

  // ── Passe la lecture : toutes les réponses s'affichent et on enchaîne
  //    sur « 3, 2, 1, Go ! » (ou, pendant le décompte, directement sur le
  //    temps de réponse) ──
  void skipToAnswering() {
    if (_state != GameFlowState.readingQuestion && _state != GameFlowState.countdown) return;
    final id = ++_flowId;
    _cancelTimers();
    _stopSpeech();
    if (_state == GameFlowState.readingQuestion) {
      _runCountdown(id, afterStop: true);
    } else {
      _countdownValue = null;
      _startAnswerTimer(id);
    }
  }

  /// Arrête tout (fin de partie, sortie de l'écran).
  void stop() {
    _flowId++;
    _cancelTimers();
    _stopSpeech();
    _countdownValue = null;
    _readingIndex = null;
    _setState(GameFlowState.idle);
  }

  void _stopSpeech() {
    _completeSpeech();
    unawaited(_tts.stop().catchError((_) => null));
  }

  /// Laisse le moteur vocal finir d'arrêter la phrase coupée : sa
  /// notification « annulée » arrive en retard et ne doit pas terminer
  /// la phrase suivante avant qu'elle soit dite.
  Future<void> _settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _speechDone = null;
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
