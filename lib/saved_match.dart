import 'logic/board.dart';
import 'logic/bot.dart';
import 'logic/game.dart';
import 'board_style.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'stack_display_style.dart';

class SavedMatch {
  const SavedMatch({
    required this.game,
    required this.boardStyle,
    required this.shardStyle,
    required this.shardColorScheme,
    required this.stackDisplayStyle,
    required this.soundsEnabled,
    required this.turnActive,
    required this.diceValues,
    this.botDifficulty,
    this.botSide = PlayerSide.black,
    this.trainingMode = false,
  });

  final GameState game;
  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool soundsEnabled;
  final bool turnActive;
  final List<int> diceValues;
  final BotDifficulty? botDifficulty;
  final PlayerSide botSide;
  final bool trainingMode;

  Map<String, Object?> toJson() => {
    'version': 1,
    'game': game.toJson(),
    'boardStyle': boardStyle.name,
    'shardStyle': shardStyle.name,
    'shardColorScheme': shardColorScheme.name,
    'stackDisplayStyle': stackDisplayStyle.name,
    'soundsEnabled': soundsEnabled,
    'turnActive': turnActive,
    'diceValues': diceValues,
    'botDifficulty': botDifficulty?.name,
    'botSide': botSide.name,
    'trainingMode': trainingMode,
  };

  factory SavedMatch.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported saved match version.');
    }

    final gameData = json['game'];
    if (gameData is! Map<String, dynamic>) {
      throw const FormatException('Saved match is missing its game state.');
    }
    final diceValuesData = json['diceValues'];
    if (diceValuesData is! List ||
        diceValuesData.any((value) => value is! int)) {
      throw const FormatException('Saved dice values are invalid.');
    }
    final diceValues = List<int>.unmodifiable(diceValuesData.cast<int>());
    if (diceValues.length > 2 ||
        diceValues.any((value) => value < 1 || value > 6)) {
      throw const FormatException('Saved dice values are invalid.');
    }
    final difficultyName = json['botDifficulty'];
    final botSideName = json['botSide'] ?? PlayerSide.black.name;
    final trainingMode = json['trainingMode'] ?? false;
    if (trainingMode is! bool) {
      throw const FormatException('Saved training mode must be a boolean.');
    }

    return SavedMatch(
      game: GameState.fromJson(gameData),
      boardStyle: _enumValue(BoardStyle.values, json['boardStyle']),
      shardStyle: _enumValue(ShardStyle.values, json['shardStyle']),
      shardColorScheme: _enumValue(
        ShardColorScheme.values,
        json['shardColorScheme'],
      ),
      stackDisplayStyle: _enumValue(
        StackDisplayStyle.values,
        json['stackDisplayStyle'],
      ),
      soundsEnabled: _readBool(json['soundsEnabled'], 'soundsEnabled'),
      turnActive: _readBool(json['turnActive'], 'turnActive'),
      diceValues: diceValues,
      botDifficulty: difficultyName == null
          ? null
          : _enumValue(BotDifficulty.values, difficultyName),
      botSide: _enumValue(PlayerSide.values, botSideName),
      trainingMode: trainingMode,
    );
  }
}

T _enumValue<T extends Enum>(List<T> values, Object? name) {
  if (name is String) {
    for (final value in values) {
      if (value.name == name) {
        return value;
      }
    }
  }
  throw FormatException('Saved enum value "$name" is invalid.');
}

bool _readBool(Object? value, String name) {
  if (value is bool) {
    return value;
  }
  throw FormatException('Saved $name must be a boolean.');
}