import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_storage.dart';
import 'app_theme.dart';
import 'board_style.dart';
import 'expert_bot_stats.dart';
import 'game_screen.dart';
import 'home_screen.dart';
import 'saved_match.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'stack_display_style.dart';
import 'supabase_config.dart';

const _preferencesStorageKey = 'shards.preferences.v1';
const _matchStorageKey = 'shards.match.v1';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: SupabaseConfig.projectUrl,
    publishableKey: SupabaseConfig.publishableKey,
  );
  final expertBotStats = await ExpertBotStats.load();
  runApp(ShardsApp(expertBotStats: expertBotStats));
}

class ShardsApp extends StatefulWidget {
  const ShardsApp({super.key, this.expertBotStats});

  final ExpertBotStats? expertBotStats;

  @override
  State<ShardsApp> createState() => _ShardsAppState();
}

class _ShardsAppState extends State<ShardsApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  late final ExpertBotStats _expertBotStats;

  BoardStyle _boardStyle = BoardStyle.offlineClassic;
  ShardStyle _shardStyle = ShardStyle.classicHexagon;
  ShardColorScheme _shardColorScheme = ShardColorScheme.classic;
  StackDisplayStyle _stackDisplayStyle = StackDisplayStyle.count;
  bool _soundsEnabled = true;
  SavedMatch? _savedMatch;
  String? _storageError;

  @override
  void initState() {
    super.initState();
    _expertBotStats = widget.expertBotStats ?? ExpertBotStats.inMemory();
    _loadPreferences();
    _loadSavedMatch();
  }

  void _loadPreferences() {
    try {
      final raw = AppStorage.read(_preferencesStorageKey);
      if (raw == null) {
        return;
      }
      final data = _decodeObject(raw, 'настроек');
      if (data['version'] != 1) {
        throw const FormatException('Unsupported preferences version.');
      }
      _boardStyle = _enumByName(BoardStyle.values, data['boardStyle']);
      _shardStyle = _enumByName(ShardStyle.values, data['shardStyle']);
      _shardColorScheme = _enumByName(
        ShardColorScheme.values,
        data['shardColorScheme'],
      );
      _stackDisplayStyle = _enumByName(
        StackDisplayStyle.values,
        data['stackDisplayStyle'],
      );
      _soundsEnabled = _readBool(data['soundsEnabled'], 'soundsEnabled');
    } catch (error, stackTrace) {
      _reportStorageError(
        'Не удалось прочитать сохранённые настройки.',
        error,
        stackTrace,
      );
    }
  }

  void _loadSavedMatch() {
    try {
      final raw = AppStorage.read(_matchStorageKey);
      if (raw != null) {
        _savedMatch = SavedMatch.fromJson(_decodeObject(raw, 'партии'));
      }
    } catch (error, stackTrace) {
      _reportStorageError(
        'Не удалось восстановить сохранённую партию.',
        error,
        stackTrace,
      );
    }
  }

  void _persistPreferences() {
    _runStorageOperation(
      'Не удалось сохранить настройки.',
      () => AppStorage.write(
        _preferencesStorageKey,
        jsonEncode({
          'version': 1,
          'boardStyle': _boardStyle.name,
          'shardStyle': _shardStyle.name,
          'shardColorScheme': _shardColorScheme.name,
          'stackDisplayStyle': _stackDisplayStyle.name,
          'soundsEnabled': _soundsEnabled,
        }),
      ),
    );
  }

  void _onMatchChanged(SavedMatch? match) {
    _runStorageOperation('Не удалось сохранить партию.', () {
      if (match == null) {
        AppStorage.remove(_matchStorageKey);
      } else {
        AppStorage.write(_matchStorageKey, jsonEncode(match.toJson()));
      }
      if (mounted) {
        setState(() {
          _savedMatch = match;
        });
      }
    });
  }

  void _runStorageOperation(String message, VoidCallback operation) {
    try {
      operation();
      if (_storageError != null && mounted) {
        setState(() {
          _storageError = null;
        });
      }
    } catch (error, stackTrace) {
      _reportStorageError(message, error, stackTrace);
    }
  }

  void _reportStorageError(
    String message,
    Object error,
    StackTrace stackTrace,
  ) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'browser persistence',
        context: ErrorDescription(message),
      ),
    );
    if (mounted) {
      setState(() {
        _storageError = message;
      });
    } else {
      _storageError = message;
    }
  }

  void _selectBoardStyle(BoardStyle style) {
    setState(() {
      _boardStyle = style;
    });
    _persistPreferences();
  }

  void _selectShardStyle(ShardStyle style) {
    setState(() {
      _shardStyle = style;
    });
    _persistPreferences();
  }

  void _selectShardColorScheme(ShardColorScheme scheme) {
    setState(() {
      _shardColorScheme = scheme;
    });
    _persistPreferences();
  }

  void _selectStackDisplayStyle(StackDisplayStyle style) {
    setState(() {
      _stackDisplayStyle = style;
    });
    _persistPreferences();
  }

  void _setSoundsEnabled(bool enabled) {
    setState(() {
      _soundsEnabled = enabled;
    });
    _persistPreferences();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Шарды',
      debugShowCheckedModeBanner: false,
      theme: AppColors.themeData,
      home: HomeScreen(
        boardStyle: _boardStyle,
        onBoardStyleChanged: _selectBoardStyle,
        shardStyle: _shardStyle,
        onShardStyleChanged: _selectShardStyle,
        shardColorScheme: _shardColorScheme,
        onShardColorSchemeChanged: _selectShardColorScheme,
        stackDisplayStyle: _stackDisplayStyle,
        onStackDisplayStyleChanged: _selectStackDisplayStyle,
        soundsEnabled: _soundsEnabled,
        onSoundsEnabledChanged: _setSoundsEnabled,
        expertBotStats: _expertBotStats,
        savedMatch: _savedMatch,
        onResumeMatch: _savedMatch == null
            ? null
            : () => _resumeMatch(_savedMatch!),
        onMatchChanged: _onMatchChanged,
        storageError: _storageError,
      ),
    );
  }

  void _resumeMatch(SavedMatch savedMatch) {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (context) => GameScreen(
          initialState: savedMatch.game,
          initialDiceValues: savedMatch.diceValues,
          initialTurnActive: savedMatch.turnActive,
          boardStyle: savedMatch.boardStyle,
          shardStyle: savedMatch.shardStyle,
          shardColorScheme: savedMatch.shardColorScheme,
          stackDisplayStyle: savedMatch.stackDisplayStyle,
          soundsEnabled: savedMatch.soundsEnabled,
          botDifficulty: savedMatch.botDifficulty,
          botSide: savedMatch.botSide,
          trainingMode: savedMatch.trainingMode,
          expertBotStats: _expertBotStats,
          onMatchChanged: _onMatchChanged,
        ),
      ),
    );
  }
}

Map<String, dynamic> _decodeObject(String raw, String name) {
  final decoded = jsonDecode(raw);
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }
  throw FormatException('Saved $name must be a JSON object.');
}

T _enumByName<T extends Enum>(List<T> values, Object? name) {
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
