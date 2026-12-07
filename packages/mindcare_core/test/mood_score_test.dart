import 'package:mindcare_core/mindcare_core.dart';
import 'package:test/test.dart';

void main() {
  test('maps scores 1 through 5 to the correct picker moods', () {
    expect(MoodScore.fromScore(1), MoodScore.veryLow);
    expect(MoodScore.fromScore(2), MoodScore.low);
    expect(MoodScore.fromScore(3), MoodScore.okay);
    expect(MoodScore.fromScore(4), MoodScore.good);
    expect(MoodScore.fromScore(5), MoodScore.great);
    expect(MoodScore.values.map((mood) => mood.score), [1, 2, 3, 4, 5]);
  });

  test('rejects scores outside 1 through 5', () {
    expect(() => MoodScore.fromScore(-1), throwsRangeError);
    expect(() => MoodScore.fromScore(0), throwsRangeError);
    expect(() => MoodScore.fromScore(6), throwsRangeError);
  });

  test('converts the lowest and highest scores back to the picker endpoints',
      () {
    expect(MoodScore.fromScore(1).index, 0);
    expect(MoodScore.fromScore(5).index, 4);
    expect(MoodScore.values[0].score, 1);
    expect(MoodScore.values[4].score, 5);
  });
}
