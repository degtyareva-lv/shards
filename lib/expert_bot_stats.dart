import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ExpertBotStats extends ChangeNotifier {
  ExpertBotStats._({
    required this._wins,
    required this._losses,
    required this._winStreak,
    required this._bonuses,
    this._preferences,
  });

  static const _storageKey = 'shards.expert_bot_stats.v1';

  final SharedPreferences? _preferences;
  Future<void> _pendingWrite = Future<void>.value();

  int _wins;
  int _losses;
  int _winStreak;
  int _bonuses;

  int get wins => _wins;
  int get losses => _losses;
  int get winStreak => _winStreak;
  int get bonuses => _bonuses;

  factory ExpertBotStats.inMemory({
    int wins = 0,
    int losses = 0,
    int winStreak = 0,
    int bonuses = 5,
  }) => ExpertBotStats._(
    wins: wins,
    losses: losses,
    winStreak: winStreak,
    bonuses: bonuses,
  );

  static Future<ExpertBotStats> load({SharedPreferences? preferences}) async {
    final store = preferences ?? await SharedPreferences.getInstance();
    final serialized = store.getString(_storageKey);
    if (serialized == null) {
      final initial = ExpertBotStats._(
        wins: 0,
        losses: 0,
        winStreak: 0,
        bonuses: 5,
        preferences: store,
      );
      await initial._persist();
      return initial;
    }

    final decoded = jsonDecode(serialized);
    if (decoded is! Map<String, dynamic> || decoded['version'] != 1) {
      throw const FormatException('Saved expert bot statistics are invalid.');
    }
    final winStreak = _readCounter(decoded, 'winStreak');
    if (winStreak > 2) {
      throw const FormatException('Saved expert bot win streak is invalid.');
    }
    return ExpertBotStats._(
      wins: _readCounter(decoded, 'wins'),
      losses: _readCounter(decoded, 'losses'),
      winStreak: winStreak,
      bonuses: _readCounter(decoded, 'bonuses'),
      preferences: store,
    );
  }

  Future<bool> recordWin() async {
    _wins++;
    _winStreak++;
    var bonusAwarded = false;
    if (_winStreak == 3) {
      _winStreak = 0;
      _bonuses++;
      bonusAwarded = true;
    }
    notifyListeners();
    await _persist();
    return bonusAwarded;
  }

  Future<void> recordLoss() async {
    _losses++;
    _winStreak = 0;
    notifyListeners();
    await _persist();
  }

  Future<void> spendBonus() async {
    if (_bonuses <= 0) {
      throw StateError('There are no expert bot undo bonuses available.');
    }
    _bonuses--;
    notifyListeners();
    await _persist();
  }

  Future<void> _persist() {
    final store = _preferences;
    if (store == null) {
      return Future<void>.value();
    }
    final serialized = jsonEncode({
      'version': 1,
      'wins': _wins,
      'losses': _losses,
      'winStreak': _winStreak,
      'bonuses': _bonuses,
    });
    final write = _pendingWrite.then((_) async {
      if (!await store.setString(_storageKey, serialized)) {
        throw StateError('Could not persist expert bot statistics.');
      }
    });
    _pendingWrite = write.catchError((Object error, StackTrace stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'expert bot statistics',
          context: ErrorDescription(
            'while saving persistent player statistics',
          ),
        ),
      );
    });
    return write;
  }
}

int _readCounter(Map<String, dynamic> data, String key) {
  final value = data[key];
  if (value is! int || value < 0) {
    throw FormatException('Saved expert bot statistic "$key" is invalid.');
  }
  return value;
}
