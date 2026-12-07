/// Daily check-in scale: 1 Very low, 2 Low, 3 Okay, 4 Good, 5 Great.
///
/// The picker uses the zero-based [index]. Store the [score] in daily mood
/// records, which Firestore allows only the active student owner to read.
enum MoodScore {
  veryLow('Very low'),
  low('Low'),
  okay('Okay'),
  good('Good'),
  great('Great');

  const MoodScore(this.label);

  final String label;

  /// Converts the picker index (0–4) to the stored daily score (1–5).
  int get score => index + 1;

  /// Converts a stored daily mood score to a picker value.
  ///
  /// Throws [RangeError] for values outside 1–5. The journal's `-1` marker
  /// represents an entry without a linked mood.
  static MoodScore fromScore(int score) {
    RangeError.checkValueInInterval(score, 1, values.length, 'score');
    return values[score - 1];
  }
}
