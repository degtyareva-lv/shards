import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shards/expert_bot_stats.dart';
import 'package:shards/game_screen.dart';
import 'package:shards/logic/board.dart';
import 'package:shards/logic/bot.dart';
import 'package:shards/logic/dice.dart';
import 'package:shards/logic/game.dart';
import 'package:shards/saved_match.dart';
import 'package:shards/shard_style.dart';
import 'package:shards/stack_display_style.dart';
import 'package:shards/sound_effects.dart';

void main() {
  testWidgets('experienced bot undo consumes one bonus after a player move', (
    tester,
  ) async {
    final stats = ExpertBotStats.inMemory(bonuses: 1);
    final matches = <SavedMatch?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          botDifficulty: BotDifficulty.experienced,
          botSide: PlayerSide.black,
          expertBotStats: stats,
          onMatchChanged: matches.add,
          random: math.Random(42),
          soundPlayer: _RecordingGameSoundPlayer(),
        ),
      ),
    );

    OutlinedButton undoButton() => tester.widget(
      find.byKey(const Key('undo-last-move')),
    );
    expect(undoButton().onPressed, isNull);
    expect(find.text('Отменить ход (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final move = matches.last!.game.legalMoves.first;
    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    await tester.tapAt(
      _centerOfCell(boardRect, move.source, whiteAtBottom: true),
    );
    await tester.pump();
    await tester.tapAt(
      _centerOfCell(boardRect, move.destination, whiteAtBottom: true),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(undoButton().onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('undo-last-move')));
    await tester.pumpAndSettle();

    expect(stats.bonuses, 0);
    expect(undoButton().onPressed, isNull);
    expect(find.text('Отменить ход (0)'), findsOneWidget);
    expect(find.byKey(const Key('roll-dice')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    expect(stats.losses, 1);
  });

  testWidgets('experienced bot win updates stats and announces streak bonus', (
    tester,
  ) async {
    final stats = ExpertBotStats.inMemory(winStreak: 2);
    final game = GameState.fromPosition(
      stacks: {
        for (var column = 0; column < 6; column++)
          Cell(17, column): [Shard(id: column + 1, owner: PlayerSide.white)],
        const Cell(16, 7): [const Shard(id: 7, owner: PlayerSide.white)],
        const Cell(2, 0): [const Shard(id: 8, owner: PlayerSide.black)],
      },
      reserve: const [],
    ).beginTurn(dieOne: 1, dieTwo: 4);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          initialDiceValues: const [1, 4],
          initialTurnActive: true,
          botDifficulty: BotDifficulty.experienced,
          botSide: PlayerSide.black,
          expertBotStats: stats,
          soundPlayer: _RecordingGameSoundPlayer(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    await tester.tapAt(
      _centerOfCell(boardRect, const Cell(16, 7), whiteAtBottom: true),
    );
    await tester.pump();
    await tester.tapAt(
      _centerOfCell(boardRect, const Cell(17, 6), whiteAtBottom: true),
    );
    await tester.pumpAndSettle();

    expect(stats.wins, 1);
    expect(stats.winStreak, 0);
    expect(stats.bonuses, 6);
    expect(find.byKey(const Key('expert-bot-bonus-awarded')), findsOneWidget);
  });

  testWidgets('online game locks the board until the local side is active', (
    tester,
  ) async {
    final deadline = DateTime.now().add(const Duration(minutes: 1));
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          onlinePlayerSide: PlayerSide.black,
          onlineTurnDeadline: deadline,
          onlineLocalName: 'Игрок',
          onlineOpponentName: 'Соперник',
          onlineGameCode: '0123',
          initialState: GameState.newGame(),
        ),
      ),
    );

    expect(find.byKey(const Key('roll-dice')), findsNothing);
    expect(find.byKey(const Key('online-turn-countdown')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          onlinePlayerSide: PlayerSide.white,
          onlineTurnDeadline: deadline,
          onlineLocalName: 'Игрок',
          onlineOpponentName: 'Соперник',
          onlineGameCode: '0123',
          initialState: GameState.newGame(),
        ),
      ),
    );

    expect(find.byKey(const Key('roll-dice')), findsOneWidget);
  });

  testWidgets('shows the board, game status, and starts a dice turn', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));

    expect(find.text('ШАРДЫ'), findsOneWidget);
    expect(find.text('Ход: Белые'), findsOneWidget);
    expect(find.text('Резерв: '), findsOneWidget);
    expect(find.byKey(const Key('game-board')), findsOneWidget);
    expect(find.byKey(const Key('roll-dice')), findsOneWidget);
    expect(find.byKey(const Key('undo-last-move')), findsNothing);

    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();

    expect(find.byKey(const Key('roll-dice')), findsOneWidget);
    expect(find.text('Бросаем...'), findsOneWidget);
    expect(find.text('Кубики бросаются...'), findsOneWidget);
    expect(find.byKey(const Key('die-0')), findsOneWidget);
    final rotationBefore = tester
        .widget<Transform>(find.byKey(const Key('die-rotation-0')))
        .transform
        .entry(0, 0);
    await tester.pump(const Duration(milliseconds: 150));
    final rotationDuring = tester
        .widget<Transform>(find.byKey(const Key('die-rotation-0')))
        .transform
        .entry(0, 0);
    expect(rotationDuring, isNot(closeTo(rotationBefore, 0.001)));
    await tester.pump(
      diceRollDuration -
          const Duration(milliseconds: 150) -
          const Duration(milliseconds: 1),
    );
    expect(find.text('Кубики бросаются...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('Кубики остановились'), findsWidgets);
    expect(find.byKey(const Key('roll-dice')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byKey(const Key('roll-dice')), findsNothing);
    expect(find.text('Выберите свой шард'), findsOneWidget);
  });

  testWidgets('board size stays fixed when the bottom controls change', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: GameScreen()));

    final initialBoardSize = tester.getSize(
      find.byKey(const Key('game-board')),
    );
    final initialControlsSize = tester.getSize(
      find.byKey(const Key('game-controls-panel')),
    );

    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();

    expect(
      tester.getSize(find.byKey(const Key('game-board'))),
      initialBoardSize,
    );
    expect(
      tester.getSize(find.byKey(const Key('game-controls-panel'))),
      initialControlsSize,
    );
  });

  testWidgets('board zoom resets and history exposes saved positions', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final savedMatches = <SavedMatch?>[];
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(onMatchChanged: savedMatches.add)),
    );
    await tester.pumpAndSettle();

    expect(savedMatches, isNotEmpty);
    final initialMatch = savedMatches.last!;
    expect(initialMatch.game.toJson(), GameState.newGame().toJson());

    TransformationController controller() => tester
        .widget<InteractiveViewer>(find.byKey(const Key('board-zoom-view')))
        .transformationController!;

    await tester.tap(find.byTooltip('Увеличить поле'));
    await tester.pump();
    expect(controller().value.getMaxScaleOnAxis(), greaterThan(1));

    await tester.tap(find.byKey(const Key('reset-board-zoom')));
    await tester.pump();
    expect(controller().value.getMaxScaleOnAxis(), closeTo(1, 0.001));

    await tester.tap(find.byKey(const Key('show-game-history')));
    await tester.pumpAndSettle();
    expect(find.text('История партии'), findsOneWidget);
    expect(find.text('Начало партии'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('disabling game sounds suppresses effects', (tester) async {
    final soundPlayer = _RecordingGameSoundPlayer();
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          soundsEnabled: false,
          soundPlayer: soundPlayer,
          random: math.Random(42),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();

    expect(soundPlayer.played, isEmpty);
  });

  testWidgets('tapping a selected shard again deselects it', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: GameScreen(random: math.Random(42))),
    );
    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    const source = Cell(2, 4);
    final sourceCenter = _centerOfCell(boardRect, source);
    await tester.tapAt(sourceCenter);
    await tester.pump();
    expect(find.text('Выберите подсвеченную ячейку'), findsOneWidget);

    await tester.tapAt(sourceCenter);
    await tester.pump();
    expect(find.text('Выберите свой шард'), findsOneWidget);
  });

  testWidgets('bot rolls, moves, and ends its turn automatically', (
    tester,
  ) async {
    final game = GameState.fromPosition(
      stacks: {
        const Cell(16, 4): [const Shard(id: 1, owner: PlayerSide.black)],
        const Cell(2, 4): [const Shard(id: 2, owner: PlayerSide.white)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
      currentPlayer: PlayerSide.black,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          botDifficulty: BotDifficulty.novice,
          random: math.Random(42),
          soundsEnabled: false,
        ),
      ),
    );

    expect(find.byKey(const Key('roll-dice')), findsNothing);
    expect(find.byKey(const Key('bot-status')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('Ход: Белые'), findsOneWidget);
    expect(find.byKey(const Key('roll-dice')), findsOneWidget);
    expect(find.byKey(const Key('bot-status')), findsNothing);
    for (var index = 0; index < 2; index++) {
      final transform = tester.widget<Transform>(
        find.byKey(Key('die-rotation-$index')),
      );
      expect(transform.transform.entry(0, 0), closeTo(1, 0.001));
    }
  });

  testWidgets('bot waits at least two seconds between shard moves', (
    tester,
  ) async {
    final game = GameState.fromPosition(
      stacks: {
        const Cell(16, 4): [const Shard(id: 1, owner: PlayerSide.black)],
        const Cell(16, 6): [const Shard(id: 2, owner: PlayerSide.black)],
        const Cell(2, 4): [const Shard(id: 3, owner: PlayerSide.white)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
      currentPlayer: PlayerSide.black,
    );
    final planningRandom = math.Random(42);
    final dice = Dice.rollTwo(random: planningRandom);
    final plan = BotPlanner.planTurn(
      turnState: game.beginTurn(dieOne: dice[0], dieTwo: dice[1]),
      dice: dice,
      difficulty: BotDifficulty.novice,
      random: planningRandom,
    );
    expect(plan.moves.length, greaterThan(1));

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          botDifficulty: BotDifficulty.novice,
          random: math.Random(42),
          soundsEnabled: false,
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 500));
    var waitForFirstMove = Duration.zero;
    while (find.text('Перемещение...').evaluate().isEmpty &&
        waitForFirstMove < const Duration(seconds: 2)) {
      await tester.pump(const Duration(milliseconds: 500));
      waitForFirstMove += const Duration(milliseconds: 50);
    }
    expect(find.text('Перемещение...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pump(const Duration(milliseconds: 1999));
    expect(find.text('Перемещение...'), findsNothing);
    await tester.pump(const Duration(milliseconds: 1));
    expect(find.text('Перемещение...'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Перемещение...'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the human shard row is at the bottom for either color', (
    tester,
  ) async {
    for (final playerSide in PlayerSide.values) {
      final game = GameState.fromPosition(
        stacks: {
          const Cell(2, 4): [const Shard(id: 1, owner: PlayerSide.white)],
          const Cell(16, 4): [const Shard(id: 2, owner: PlayerSide.black)],
        },
        reserve: [
          for (var id = 100; id < 110; id++) Shard(id: id, owner: null),
        ],
        currentPlayer: playerSide,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GameScreen(
            key: ValueKey(playerSide),
            initialState: game,
            botDifficulty: BotDifficulty.novice,
            botSide: playerSide.opponent,
            random: math.Random(42),
            soundsEnabled: false,
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('roll-dice')));
      await tester.pump();
      await tester.pump(diceRollDuration + const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Выберите свой шард'), findsOneWidget);

      final boardRect = tester.getRect(find.byKey(const Key('game-board')));
      final homeCell = Cell(playerSide == PlayerSide.white ? 2 : 16, 4);
      await tester.tapAt(
        _centerOfCell(
          boardRect,
          homeCell,
          whiteAtBottom: playerSide == PlayerSide.white,
        ),
      );
      await tester.pump();

      expect(
        find.byKey(
          Key(
            playerSide == PlayerSide.white
                ? 'board-white-at-bottom'
                : 'board-black-at-bottom',
          ),
        ),
        findsOneWidget,
        reason: playerSide.name,
      );
      expect(
        find.text('Выберите подсвеченную ячейку'),
        findsOneWidget,
        reason: playerSide.name,
      );
    }
  });

  testWidgets('layered stacks remain visible beyond their cell', (
    tester,
  ) async {
    const stackCell = Cell(8, 4);
    final game = GameState.fromPosition(
      stacks: {
        stackCell: [
          for (var id = 1; id <= 5; id++)
            Shard(id: id, owner: PlayerSide.white),
        ],
        const Cell(10, 4): [const Shard(id: 6, owner: PlayerSide.black)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
    );
    const captureKey = Key('stack-paint-capture');

    Future<Color> renderStackPixel(StackDisplayStyle displayStyle) async {
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: captureKey,
            child: GameScreen(
              initialState: game,
              stackDisplayStyle: displayStyle,
            ),
          ),
        ),
      );
      await tester.pump();

      final boardRect = tester.getRect(find.byKey(const Key('game-board')));
      final unit = math.min(boardRect.width / 10.5, boardRect.height / 15.011);
      final radius = ShardStyle.classicHexagon.radiusForCell(unit);
      final center = _centerOfCell(boardRect, stackCell);
      final sample = Offset(
        center.dx,
        center.dy + unit / math.sqrt(3) + stackLayerSpacing(radius, 5) * 2,
      );
      return _pixelAt(tester, captureKey, sample);
    }

    final singleShardPixel = await renderStackPixel(StackDisplayStyle.count);
    final layeredStackPixel = await renderStackPixel(StackDisplayStyle.layered);

    expect(layeredStackPixel, isNot(singleShardPixel));
  });

  testWidgets('training mode displays white at the bottom and maps taps', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(trainingMode: true, random: math.Random(42)),
      ),
    );
    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    final unit = math.min(boardRect.width / 10.5, boardRect.height / 15.011);
    final boardWidth = math.min(
      boardRect.width,
      boardRect.height * 10.5 / 15.011,
    );
    final boardHeight = math.min(
      boardRect.height,
      boardRect.width * 15.011 / 10.5,
    );
    final boardLeft = boardRect.left + (boardRect.width - boardWidth) / 2;
    final boardTop = boardRect.top + (boardRect.height - boardHeight) / 2;
    const whiteCell = Cell(2, 4);
    final rowOffset = whiteCell.row.isOdd ? -0.5 : 0.0;
    final logicalWhiteCenter = Offset(
      boardLeft + (rowOffset + whiteCell.column + 1) * unit,
      boardTop +
          unit / math.sqrt(3) +
          (whiteCell.row - 1) * unit * math.sqrt(3) / 2,
    );
    final visibleWhiteCenter = Offset(
      2 * boardRect.center.dx - logicalWhiteCenter.dx,
      2 * boardRect.center.dy - logicalWhiteCenter.dy,
    );

    await tester.tapAt(visibleWhiteCenter);
    await tester.pump();

    expect(find.text('Выберите подсвеченную ячейку'), findsOneWidget);
  });

  testWidgets('training can undo the last shard move', (tester) async {
    const source = Cell(6, 1);
    final dice = Dice.rollTwo(random: math.Random(42));
    final destination = Board.trace(
      source,
      HexDirection.east,
      dice.first,
    )!.last;
    final game = GameState.fromPosition(
      stacks: {
        source: [const Shard(id: 1, owner: PlayerSide.white)],
        destination: [const Shard(id: 2, owner: PlayerSide.black)],
        const Cell(4, 4): [const Shard(id: 4, owner: PlayerSide.white)],
        const Cell(16, 8): [const Shard(id: 3, owner: PlayerSide.black)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          random: math.Random(42),
          trainingMode: true,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    await tester.tapAt(_centerOfCell(boardRect, source, whiteAtBottom: true));
    await tester.pump();
    await tester.tapAt(
      _centerOfCell(boardRect, destination, whiteAtBottom: true),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text('3 : 1'), findsOneWidget);
    expect(find.byKey(const Key('training-lock-legend')), findsOneWidget);
    final undoButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('undo-last-move')),
    );
    expect(undoButton.onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('undo-last-move')));
    await tester.pump();

    expect(find.text('2 : 2'), findsOneWidget);
    expect(find.text('Выберите свой шард'), findsOneWidget);
    expect(find.byKey(const Key('training-lock-legend')), findsNothing);
    expect(find.byKey(const Key('undo-last-move')), findsNothing);
  });

  testWidgets('flips a captured stack after the shard flight', (tester) async {
    const source = Cell(6, 1);
    final soundPlayer = _RecordingGameSoundPlayer();
    final dice = Dice.rollTwo(random: math.Random(42));
    final destination = Board.trace(
      source,
      HexDirection.east,
      dice.first,
    )!.last;
    final game = GameState.fromPosition(
      stacks: {
        source: [const Shard(id: 1, owner: PlayerSide.white)],
        destination: [const Shard(id: 2, owner: PlayerSide.black)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          random: math.Random(42),
          soundPlayer: soundPlayer,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    final unit = math.min(boardRect.width / 10.5, boardRect.height / 15.011);
    final boardWidth = math.min(
      boardRect.width,
      boardRect.height * 10.5 / 15.011,
    );
    final boardHeight = math.min(
      boardRect.height,
      boardRect.width * 15.011 / 10.5,
    );
    final boardLeft = boardRect.left + (boardRect.width - boardWidth) / 2;
    final boardTop = boardRect.top + (boardRect.height - boardHeight) / 2;

    Offset centerOf(Cell cell) {
      final rowOffset = cell.row == 1 || cell.row == 17
          ? 1.5
          : cell.row.isOdd
          ? -0.5
          : 0.0;
      return Offset(
        boardLeft + (rowOffset + cell.column + 1) * unit,
        boardTop +
            unit / math.sqrt(3) +
            (cell.row - 1) * unit * math.sqrt(3) / 2,
      );
    }

    await tester.tapAt(centerOf(source));
    await tester.pump();
    expect(soundPlayer.played, [GameSound.diceRoll, GameSound.shardSelect]);
    expect(find.text('Выберите подсвеченную ячейку'), findsOneWidget);
    await tester.tapAt(centerOf(destination));
    await tester.pump();
    expect(soundPlayer.played, [
      GameSound.diceRoll,
      GameSound.shardSelect,
      GameSound.move,
    ]);
    expect(find.text('Перемещение...'), findsOneWidget);
    expect(find.text('2 : 0'), findsOneWidget);

    await tester.pump(Duration(milliseconds: 210 + dice.first * 65));
    expect(soundPlayer.played, [
      GameSound.diceRoll,
      GameSound.shardSelect,
      GameSound.move,
      GameSound.capture,
    ]);
    expect(find.text('Переворот пленённых шардов...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Переворот пленённых шардов...'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Переворот пленённых шардов...'), findsNothing);
    expect(soundPlayer.played, [
      GameSound.diceRoll,
      GameSound.shardSelect,
      GameSound.move,
      GameSound.capture,
      GameSound.victory,
    ]);
  });

  testWidgets(
    'shows no reserve placement notice and ends turn after full home row',
    (tester) async {
      final stacks = <Cell, List<Shard>>{
        for (var column = 0; column < 10; column++)
          Cell(2, column): [Shard(id: 100 + column, owner: PlayerSide.white)],
        const Cell(9, 1): [const Shard(id: 1, owner: PlayerSide.white)],
        const Cell(11, 1): [const Shard(id: 3, owner: PlayerSide.white)],
        const Cell(16, 8): [const Shard(id: 2, owner: PlayerSide.black)],
      };
      var state = GameState.fromPosition(
        stacks: stacks,
        reserve: [
          for (var id = 200; id < 210; id++) Shard(id: id, owner: null),
        ],
      ).beginTurn(dieOne: 1, dieTwo: 2);
      state = state.move(shardId: 1, direction: HexDirection.west, distance: 1);
      final secondMove = state.legalMoves.firstWhere(
        (move) => move.distance == 2 && move.source.row != 2,
      );
      state = state.move(
        shardId: secondMove.shardId,
        direction: secondMove.direction,
        distance: secondMove.distance,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: GameScreen(
            initialState: state,
            initialDiceValues: const [1, 2],
            initialTurnActive: true,
            random: math.Random(42),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('no-reserve-space-notice')), findsOneWidget);
      expect(find.byKey(const Key('place-reserve')), findsNothing);

      await tester.pump(const Duration(seconds: 2));

      expect(find.byKey(const Key('no-reserve-space-notice')), findsNothing);
      expect(find.byKey(const Key('roll-dice')), findsOneWidget);
    },
  );

  testWidgets('plays the reserve sound when a shard is placed', (tester) async {
    const source = Cell(9, 1);
    const redDestination = Cell(9, 0);
    const opponentCell = Cell(16, 8);
    final game = GameState.fromPosition(
      stacks: {
        source: [const Shard(id: 1, owner: PlayerSide.white)],
        opponentCell: [const Shard(id: 2, owner: PlayerSide.black)],
      },
      reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
    );
    final soundPlayer = _RecordingGameSoundPlayer();

    await tester.pumpWidget(
      MaterialApp(
        home: GameScreen(
          initialState: game,
          random: math.Random(42),
          soundPlayer: soundPlayer,
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('roll-dice')));
    await tester.pump();
    await tester.pump(diceRollDuration);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 500));

    final boardRect = tester.getRect(find.byKey(const Key('game-board')));
    await tester.tapAt(_centerOfCell(boardRect, source));
    await tester.pump();
    await tester.tapAt(_centerOfCell(boardRect, redDestination));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byKey(const Key('place-reserve')), findsOneWidget);
    await tester.tap(find.byKey(const Key('place-reserve')));
    await tester.pump();
    await tester.tapAt(_centerOfCell(boardRect, const Cell(2, 0)));
    await tester.pump();

    expect(soundPlayer.played, [
      GameSound.diceRoll,
      GameSound.shardSelect,
      GameSound.move,
      GameSound.reservePlacement,
    ]);
  });
}

class _RecordingGameSoundPlayer implements GameSoundPlayer {
  final List<GameSound> played = [];

  @override
  void play(GameSound sound) => played.add(sound);

  @override
  void dispose() {}
}

Offset _centerOfCell(Rect boardRect, Cell cell, {bool whiteAtBottom = false}) {
  final unit = math.min(boardRect.width / 10.5, boardRect.height / 15.011);
  final boardWidth = math.min(
    boardRect.width,
    boardRect.height * 10.5 / 15.011,
  );
  final boardHeight = math.min(
    boardRect.height,
    boardRect.width * 15.011 / 10.5,
  );
  final boardLeft = boardRect.left + (boardRect.width - boardWidth) / 2;
  final boardTop = boardRect.top + (boardRect.height - boardHeight) / 2;
  final rowOffset = cell.row == 1 || cell.row == 17
      ? 1.5
      : cell.row.isOdd
      ? -0.5
      : 0.0;
  final center = Offset(
    boardLeft + (rowOffset + cell.column + 1) * unit,
    boardTop + unit / math.sqrt(3) + (cell.row - 1) * unit * math.sqrt(3) / 2,
  );
  return whiteAtBottom
      ? Offset(
          2 * boardRect.center.dx - center.dx,
          2 * boardRect.center.dy - center.dy,
        )
      : center;
}

Future<Color> _pixelAt(
  WidgetTester tester,
  Key boundaryKey,
  Offset point,
) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(boundaryKey),
  );
  final bounds = tester.getRect(find.byKey(boundaryKey));
  final pixel = await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) {
        throw StateError('Unable to read rendered stack pixels.');
      }
      final x = ((point.dx - bounds.left) * image.width / bounds.width)
          .floor()
          .clamp(0, image.width - 1);
      final y = ((point.dy - bounds.top) * image.height / bounds.height)
          .floor()
          .clamp(0, image.height - 1);
      final offset = (y * image.width + x) * 4;
      return Color.fromARGB(
        data.getUint8(offset + 3),
        data.getUint8(offset),
        data.getUint8(offset + 1),
        data.getUint8(offset + 2),
      );
    } finally {
      image.dispose();
    }
  });
  if (pixel == null) {
    throw StateError('Unable to capture rendered stack pixels.');
  }
  return pixel;
}
