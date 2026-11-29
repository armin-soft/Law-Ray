/// Integer ratios are retained until the final display rounding step.
class Score {
  const Score({
    required this.correct,
    required this.wrong,
    required this.unanswered,
  }) : assert(correct >= 0 && wrong >= 0 && unanswered >= 0);
  final int correct, wrong, unanswered;
  int get total => correct + wrong + unanswered;
  int get answered => correct + wrong;
  int get roundedPercent =>
      total == 0 ? 0 : (correct * 200 + total) ~/ (2 * total);
  String get percentText => ratioPercentText(correct, total);
  double get fraction => total == 0 ? 0 : correct / total;
  Score operator +(Score other) => Score(
    correct: correct + other.correct,
    wrong: wrong + other.wrong,
    unanswered: unanswered + other.unanswered,
  );
}

String ratioPercentText(int numerator, int denominator) {
  if (numerator < 0 || denominator < 0 || numerator > denominator)
    throw ArgumentError('Invalid ratio.');
  if (denominator == 0) return '—';
  final hundredths = (numerator * 20000 + denominator) ~/ (2 * denominator);
  return '${hundredths ~/ 100}٫${(hundredths % 100).toString().padLeft(2, '0')}';
}
