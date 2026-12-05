import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shards/expert_bot_stats.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'first run seeds five bonuses and persists the three-win reward',
    () async {
      SharedPreferences.setMockInitialValues({});
      final stats = await ExpertBotStats.load();

      expect(stats.wins, 0);
      expect(stats.losses, 0);
      expect(stats.winStreak, 0);
      expect(stats.bonuses, 5);

      expect(await stats.recordWin(), isFalse);
      expect(await stats.recordWin(), isFalse);
      expect(stats.winStreak, 2);
      expect(await stats.recordWin(), isTrue);
      expect(stats.wins, 3);
      expect(stats.winStreak, 0);
      expect(stats.bonuses, 6);

      await stats.spendBonus();
      final reloaded = await ExpertBotStats.load();
      expect(reloaded.wins, 3);
      expect(reloaded.winStreak, 0);
      expect(reloaded.bonuses, 5);
    },
  );

  test('a loss resets the streak without changing the bonus balance', () async {
    SharedPreferences.setMockInitialValues({});
    final stats = await ExpertBotStats.load();
    await stats.recordWin();
    await stats.recordWin();
    await stats.recordLoss();

    expect(stats.losses, 1);
    expect(stats.winStreak, 0);
    expect(stats.bonuses, 5);
  });
}
