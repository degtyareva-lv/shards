import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shards/board_style.dart';
import 'package:shards/logic/board.dart';
import 'package:shards/logic/bot.dart';
import 'package:shards/logic/game.dart';
import 'package:shards/saved_match.dart';
import 'package:shards/shard_colors.dart';
import 'package:shards/shard_style.dart';
import 'package:shards/stack_display_style.dart';

void main() {
  test('saved match round-trips settings and an active game turn', () {
    final match = SavedMatch(
      game: GameState.newGame().beginTurn(dieOne: 2, dieTwo: 5),
      boardStyle: BoardStyle.offlineClassic,
      shardStyle: ShardStyle.classicHexagon,
      shardColorScheme: ShardColorScheme.classic,
      stackDisplayStyle: StackDisplayStyle.count,
      soundsEnabled: false,
      turnActive: true,
      diceValues: const [2, 5],
      botDifficulty: BotDifficulty.experienced,
      botSide: PlayerSide.black,
    );

    final restored = SavedMatch.fromJson(
      jsonDecode(jsonEncode(match.toJson())) as Map<String, dynamic>,
    );

    expect(restored.game.toJson(), match.game.toJson());
    expect(restored.boardStyle, match.boardStyle);
    expect(restored.shardStyle, match.shardStyle);
    expect(restored.shardColorScheme, match.shardColorScheme);
    expect(restored.stackDisplayStyle, match.stackDisplayStyle);
    expect(restored.soundsEnabled, isFalse);
    expect(restored.turnActive, isTrue);
    expect(restored.diceValues, [2, 5]);
    expect(restored.botDifficulty, BotDifficulty.experienced);
    expect(restored.botSide, PlayerSide.black);
  });

  test('restores older v1 matches with omitted bot fields', () {
    final data = {
      'version': 1,
      'game': GameState.newGame().toJson(),
      'boardStyle': BoardStyle.offlineClassic.name,
      'shardStyle': ShardStyle.classicHexagon.name,
      'shardColorScheme': ShardColorScheme.classic.name,
      'stackDisplayStyle': StackDisplayStyle.count.name,
      'soundsEnabled': true,
      'turnActive': false,
      'diceValues': <int>[],
    };

    final restored = SavedMatch.fromJson(data);

    expect(restored.botDifficulty, isNull);
    expect(restored.botSide, PlayerSide.black);
    expect(restored.trainingMode, isFalse);
  });

  test('rejects corrupted dice values', () {
    final data = {
      'version': 1,
      'game': GameState.newGame().toJson(),
      'boardStyle': BoardStyle.offlineClassic.name,
      'shardStyle': ShardStyle.classicHexagon.name,
      'shardColorScheme': ShardColorScheme.classic.name,
      'stackDisplayStyle': StackDisplayStyle.count.name,
      'soundsEnabled': true,
      'turnActive': true,
      'diceValues': <int>[0, 7],
    };

    expect(
      () => SavedMatch.fromJson(data),
      throwsA(isA<FormatException>()),
    );
  });
}
