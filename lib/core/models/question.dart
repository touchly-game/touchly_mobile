/// Question de jeu (table `questions`).
class Question {
  final String id;
  final String questionText;
  final String answerA;
  final String answerB;
  final String answerC;
  final String correctAnswer;
  final int difficulty;
  final bool isDemo;
  final String? anecdote;
  final String? anecdoteSource;
  final String? anecdoteSourceUrl;

  const Question({
    required this.id,
    required this.questionText,
    required this.answerA,
    required this.answerB,
    required this.answerC,
    required this.correctAnswer,
    this.difficulty = 1,
    this.isDemo = false,
    this.anecdote,
    this.anecdoteSource,
    this.anecdoteSourceUrl,
  });

  factory Question.fromMap(Map<String, dynamic> m) => Question(
        id: m['id'] as String,
        questionText: m['question_text'] as String,
        answerA: m['answer_a'] as String? ?? '',
        answerB: m['answer_b'] as String? ?? '',
        answerC: m['answer_c'] as String? ?? '',
        correctAnswer: (m['correct_answer'] as String? ?? 'A').trim().toUpperCase(),
        difficulty: (m['difficulty'] as num?)?.toInt() ?? 1,
        isDemo: m['is_demo'] as bool? ?? false,
        anecdote: m['anecdote'] as String?,
        anecdoteSource: m['anecdote_source'] as String?,
        anecdoteSourceUrl: m['anecdote_source_url'] as String?,
      );

  bool get hasAnecdote => anecdote != null && anecdote!.trim().isNotEmpty;

  String text(String letter) {
    switch (letter) {
      case 'A':
        return answerA;
      case 'B':
        return answerB;
      case 'C':
        return answerC;
      default:
        return '';
    }
  }
}
