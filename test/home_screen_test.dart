import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shards/app_theme.dart';
import 'package:shards/board_style.dart';
import 'package:shards/expert_bot_stats.dart';
import 'package:shards/game_screen.dart';
import 'package:shards/home_screen.dart';
import 'package:shards/logic/board.dart';
import 'package:shards/main.dart';
import 'package:shards/rules_screen.dart';
import 'package:shards/shard_colors.dart';
import 'package:shards/shard_style.dart';
import 'package:shards/stack_display_style.dart';
import 'package:shards/training_screen.dart';

void main() {
  test('game and training defaults match the offline classic appearance', () {
    const home = HomeScreen();
    const game = GameScreen();
    const training = TrainingScreen();

    expect(home.boardStyle, BoardStyle.offlineClassic);
    expect(game.boardStyle, BoardStyle.offlineClassic);
    expect(training.boardStyle, BoardStyle.offlineClassic);
    expect(game.shardStyle, ShardStyle.classicHexagon);
    expect(training.shardStyle, ShardStyle.classicHexagon);
    expect(game.shardColorScheme, ShardColorScheme.classic);
    expect(training.shardColorScheme, ShardColorScheme.classic);
  });

  test('all shard styles render 20% smaller than their previous sizes', () {
    const cellWidth = 100.0;
    const previousCellScales = {
      ShardStyle.classicHexagon: 0.9,
      ShardStyle.roundedHexagon: 0.9,
      ShardStyle.roundedHexagon60: 0.75,
      ShardStyle.circle: 0.7,
    };

    for (final entry in previousCellScales.entries) {
      final bounds = shardShapePath(
        Offset.zero,
        entry.key.radiusForCell(cellWidth),
        entry.key,
      ).getBounds();

      expect(
        bounds.width,
        closeTo(cellWidth * entry.value * 0.8, 0.001),
        reason: entry.key.name,
      );
    }
  });

  test('layered stack height grows with every additional shard', () {
    const radius = 10.0;
    final twoShards = stackLayerSpacing(radius, 2);
    final fiveShards = stackLayerSpacing(radius, 5) * 4;
    final tenShards = stackLayerSpacing(radius, 10) * 9;
    final thirtyShards = stackLayerSpacing(radius, 30) * 29;

    expect(stackLayerSpacing(radius, 1), 0);
    expect(fiveShards, greaterThan(twoShards));
    expect(tenShards, greaterThan(fiveShards));
    expect(thirtyShards, greaterThan(tenShards));
  });

  test('all styles give both short end rows one distinct color', () {
    for (final style in BoardStyle.values) {
      final palette = style.palette;
      final topColors = {
        for (var column = 0; column < 7; column++)
          palette.cellColorFor(row: 1, column: column, isRed: false),
      };
      final bottomColors = {
        for (var column = 0; column < 7; column++)
          palette.cellColorFor(row: 17, column: column, isRed: false),
      };

      expect(topColors, hasLength(1), reason: style.name);
      expect(bottomColors, hasLength(1), reason: style.name);
      expect(bottomColors.single, topColors.single, reason: style.name);
      expect(topColors.single, isNot(palette.cellColor), reason: style.name);
      expect(
        topColors.single,
        isNot(palette.alternateCellColor),
        reason: style.name,
      );
    }
  });

  testWidgets('menu opens the formatted rules from RULES.md', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    expect(find.byKey(const Key('home-new-game')), findsOneWidget);
    expect(find.byKey(const Key('home-rules')), findsOneWidget);
    expect(find.byKey(const Key('home-training')), findsOneWidget);
    expect(find.byKey(const Key('home-settings')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-rules')));
    await tester.pumpAndSettle();

    expect(find.text('Краткая памятка'), findsOneWidget);
    expect(find.text('Бросьте два кубика.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Завершение партии'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Завершение партии'), findsOneWidget);
    expect(find.text('Краткая памятка'), findsNothing);
  });

  testWidgets('settings and rules use the global parchment theme', (
    tester,
  ) async {
    await tester.pumpWidget(const ShardsApp());

    final appTheme = tester
        .widget<MaterialApp>(find.byType(MaterialApp))
        .theme!;
    expect(appTheme.colorScheme.brightness, Brightness.light);
    expect(appTheme.scaffoldBackgroundColor, AppColors.canvas);

    final settingsButton = find.byKey(const Key('home-settings'));
    await tester.ensureVisible(settingsButton);
    await tester.tap(settingsButton);
    await tester.pumpAndSettle();
    final settingsTheme = Theme.of(
      tester.element(find.byKey(const Key('settings-list'))),
    );
    expect(settingsTheme.scaffoldBackgroundColor, AppColors.canvas);
    expect(settingsTheme.colorScheme.surface, AppColors.surface);

    await tester.pumpWidget(
      MaterialApp(theme: AppColors.themeData, home: const RulesScreen()),
    );
    await tester.pump();
    final rulesAppBar = find.byType(AppBar);
    final rulesTheme = Theme.of(tester.element(rulesAppBar));
    expect(rulesTheme.scaffoldBackgroundColor, AppColors.canvas);
    expect(rulesTheme.colorScheme.surface, AppColors.surface);
  });

  testWidgets('new game opens the playable board', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));

    await tester.tap(find.byKey(const Key('home-new-game')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('game-board')), findsOneWidget);
    expect(find.text('Ход: Белые'), findsOneWidget);
    final gameTheme = tester.widget<Theme>(
      find
          .ancestor(
            of: find.byKey(const Key('game-board')),
            matching: find.byType(Theme),
          )
          .first,
    );
    expect(gameTheme.data.colorScheme.surface, AppColors.surface);
    expect(
      tester
          .widget<Scaffold>(find.byKey(const Key('game-screen-scaffold')))
          .backgroundColor,
      AppColors.canvas,
    );
  });

  testWidgets('bot menu offers both difficulty levels', (tester) async {
    final expertStats = ExpertBotStats.inMemory(
      wins: 2,
      losses: 1,
      winStreak: 2,
      bonuses: 4,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(soundsEnabled: false, expertBotStats: expertStats),
      ),
    );
    expect(find.byKey(const Key('home-expert-bot-stats')), findsOneWidget);
    expect(find.byKey(const Key('home-expert-bot-bonuses')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-bot')));
    await tester.pumpAndSettle();
    expect(find.text('Выберите сложность'), findsOneWidget);
    expect(find.byKey(const Key('experienced-bot-stats')), findsOneWidget);
    expect(find.textContaining('Бонусы 4'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bot-difficulty-experienced')));
    await tester.pumpAndSettle();
    expect(find.text('Жребий определил цвет'), findsOneWidget);
    final lotResult = tester
        .widget<Text>(find.byKey(const Key('bot-lot-result')))
        .data!;
    final playerSide = lotResult.contains('белыми')
        ? PlayerSide.white
        : PlayerSide.black;

    final opponentLine = tester
        .widget<Text>(find.byKey(const Key('bot-lot-opponent')))
        .data!;
    expect(lotResult, isNot(contains('за')));
    expect(opponentLine, isNot(contains('за')));
    expect(find.byKey(const Key('bot-lot-countdown')), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.byKey(const Key('bot-lot-result')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(find.byKey(const Key('bot-lot-result')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    final botGame = tester.widget<GameScreen>(find.byType(GameScreen));
    expect(botGame.botDifficulty?.label, 'Опытный');
    expect(botGame.botSide, playerSide.opponent);
    expect(botGame.soundsEnabled, isFalse);
    expect(find.byKey(const Key('bot-difficulty-indicator')), findsOneWidget);
    expect(find.byKey(const Key('bot-player-color')), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-game')));
    await tester.pumpAndSettle();
    expect(find.text('Жребий перед новой партией'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-bot-new-game')));
    await tester.pumpAndSettle();
    expect(find.byType(GameScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('training starts a labeled practice game and can return', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeScreen(soundsEnabled: false)),
    );

    final trainingButton = find.byKey(const Key('home-training'));
    await tester.ensureVisible(trainingButton);
    await tester.tap(trainingButton);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-training')), findsOneWidget);

    await tester.tap(find.byKey(const Key('start-training')));
    await tester.pumpAndSettle();
    expect(find.text('ТРЕНИРОВКА'), findsOneWidget);
    expect(
      tester.widget<GameScreen>(find.byType(GameScreen)).soundsEnabled,
      isFalse,
    );

    await tester.tap(find.byKey(const Key('back-to-menu')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('start-training')), findsOneWidget);
  });

  testWidgets('settings sections apply field, shape, and color choices', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ShardsApp());

    final settingsButton = find.byKey(const Key('home-settings'));
    await tester.ensureVisible(settingsButton);
    await tester.tap(settingsButton);
    await tester.pumpAndSettle();

    final soundToggle = find.byKey(const Key('settings-game-sounds-toggle'));
    expect(soundToggle, findsOneWidget);
    expect(tester.widget<SwitchListTile>(soundToggle).value, isTrue);
    await tester.tap(soundToggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(soundToggle).value, isFalse);

    expect(
      tester.getTopLeft(find.text('Оформление поля')).dy,
      lessThan(tester.getTopLeft(find.text('Форма шардов')).dy),
    );
    expect(find.byKey(const Key('select-style-classic')), findsNothing);
    expect(
      find.byKey(const Key('select-shard-style-classicHexagon')),
      findsNothing,
    );
    expect(find.byKey(const Key('select-color-scheme-classic')), findsNothing);
    expect(
      find.byKey(const Key('select-stack-display-style-count')),
      findsNothing,
    );

    await tester.tap(find.text('Оформление поля'));
    await tester.pumpAndSettle();

    expect(BoardStyle.values, hasLength(6));
    for (final style in BoardStyle.values) {
      expect(find.byKey(Key('select-style-${style.name}')), findsOneWidget);
    }

    final offlineClassic = find.byKey(const Key('select-style-offlineClassic'));
    await tester.ensureVisible(offlineClassic);
    expect(
      find.descendant(
        of: find.byKey(const Key('board-style-offlineClassic')),
        matching: find.byKey(const Key('selected-style-offlineClassic')),
      ),
      findsOneWidget,
    );
    await tester.tap(offlineClassic);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Форма шардов'));
    await tester.tap(find.text('Форма шардов'));
    await tester.pumpAndSettle();

    expect(ShardStyle.values, hasLength(4));
    for (final style in ShardStyle.values) {
      expect(
        find.byKey(Key('select-shard-style-${style.name}')),
        findsOneWidget,
      );
    }
    expect(find.byKey(const Key('selected-shard-style')), findsOneWidget);

    final classicShardStyle = find.byKey(
      const Key('shard-style-classicHexagon'),
    );
    final smallerRoundedStyle = find.byKey(
      const Key('select-shard-style-roundedHexagon60'),
    );
    expect(
      find.descendant(
        of: classicShardStyle,
        matching: find.byKey(const Key('selected-shard-style')),
      ),
      findsOneWidget,
    );
    await tester.ensureVisible(smallerRoundedStyle);
    await tester.tap(smallerRoundedStyle);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('shard-style-roundedHexagon60')),
        matching: find.byKey(const Key('selected-shard-style')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: classicShardStyle,
        matching: find.byKey(const Key('selected-shard-style')),
      ),
      findsNothing,
    );

    await tester.ensureVisible(find.text('Цвет шардов'));
    await tester.tap(find.text('Цвет шардов'));
    await tester.pumpAndSettle();
    expect(ShardColorScheme.values, hasLength(2));
    expect(
      find.descendant(
        of: find.byKey(const Key('color-scheme-classic')),
        matching: find.byKey(const Key('selected-color-scheme')),
      ),
      findsOneWidget,
    );
    final chocolateCream = find.byKey(
      const Key('select-color-scheme-chocolateCream'),
    );
    expect(chocolateCream, findsOneWidget);
    await tester.ensureVisible(chocolateCream);
    await tester.tap(chocolateCream);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Отображение стопки'));
    await tester.tap(find.text('Отображение стопки'));
    await tester.pumpAndSettle();
    expect(StackDisplayStyle.values, hasLength(2));
    expect(
      find.descendant(
        of: find.byKey(const Key('stack-display-style-count')),
        matching: find.byKey(const Key('selected-stack-display-style')),
      ),
      findsOneWidget,
    );
    final layeredStyle = find.byKey(
      const Key('select-stack-display-style-layered'),
    );
    await tester.ensureVisible(layeredStyle);
    await tester.tap(layeredStyle);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-new-game')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<GameScreen>(find.byType(GameScreen)).shardStyle,
      ShardStyle.roundedHexagon60,
    );
    expect(
      tester.widget<GameScreen>(find.byType(GameScreen)).shardColorScheme,
      ShardColorScheme.chocolateCream,
    );
    expect(
      tester.widget<GameScreen>(find.byType(GameScreen)).stackDisplayStyle,
      StackDisplayStyle.layered,
    );
    expect(
      tester.widget<GameScreen>(find.byType(GameScreen)).soundsEnabled,
      isFalse,
    );
    final gameScaffold = tester.widget<Scaffold>(
      find.byKey(const Key('game-screen-scaffold')),
    );
    expect(gameScaffold.backgroundColor, AppColors.canvas);
  });
}
