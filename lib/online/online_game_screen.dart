import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../logic/board.dart';
import '../logic/game.dart';
import '../game_screen.dart';
import 'online_service.dart';

class OnlineGameScreen extends StatefulWidget {
  const OnlineGameScreen({
    super.key,
    required this.service,
    required this.initialRoom,
    required this.localProfile,
  });

  final OnlineService service;
  final Map<String, dynamic> initialRoom;
  final Map<String, dynamic> localProfile;

  @override
  State<OnlineGameScreen> createState() => _OnlineGameScreenState();
}

class _OnlineGameScreenState extends State<OnlineGameScreen> {
  late Map<String, dynamic> _room;
  late final String _localId;
  StreamSubscription<Map<String, dynamic>>? _roomSubscription;
  Future<void> _writeQueue = Future<void>.value();
  Map<String, dynamic>? _opponent;
  String? _error;
  String? _lastSubmittedState;
  String? _lastRoomState;
  int _screenGeneration = 0;
  bool _timeoutSubmitted = false;
  bool _timeoutRetryAvailable = false;
  String? _loadedOpponentId;
  GameState? _pendingGame;
  List<int>? _pendingDice;
  bool _pendingTurnActive = false;
  String? _pendingSubmissionKey;

  String get _gameId => _room['id'] as String;

  bool get _isWhite => _room['white_player_id'] == _localId;

  PlayerSide get _localSide => _isWhite ? PlayerSide.white : PlayerSide.black;

  @override
  void initState() {
    super.initState();
    _room = Map<String, dynamic>.from(widget.initialRoom);
    _localId = widget.service.currentUser!.id;
    _lastRoomState = _encodeJson(_room['board_state']);
    _loadOpponent();
    _roomSubscription = widget.service.watchGame(_gameId).listen(
      _applyRoomUpdate,
      onError: (Object error, StackTrace stackTrace) {
        if (mounted) setState(() => _error = 'Связь с комнатой потеряна: $error');
      },
    );
  }

  @override
  void dispose() {
    _roomSubscription?.cancel();
    super.dispose();
  }

  Object? _canonicalJson(Object? value) {
    if (value is Map) {
      final sorted = SplayTreeMap<String, Object?>();
      for (final entry in value.entries) {
        if (entry.key is! String) {
          throw const FormatException('JSON object keys must be strings.');
        }
        sorted[entry.key as String] = _canonicalJson(entry.value);
      }
      return sorted;
    }
    if (value is List) {
      return value.map(_canonicalJson).toList(growable: false);
    }
    return value;
  }

  String _encodeJson(Object? value) => jsonEncode(_canonicalJson(value));

  Future<void> _loadOpponent() async {
    final opponentId = _isWhite
        ? _room['black_player_id'] as String?
        : _room['white_player_id'] as String?;
    if (opponentId == null || opponentId == _loadedOpponentId) return;
    _loadedOpponentId = opponentId;
    try {
      final profile = await widget.service.getProfileById(opponentId);
      if (mounted) setState(() => _opponent = profile);
    } catch (error) {
      _loadedOpponentId = null;
      if (mounted) setState(() => _error = 'Не удалось загрузить соперника: $error');
    }
  }

  void _applyRoomUpdate(Map<String, dynamic> updatedRoom) {
    final stateJson = _encodeJson(updatedRoom['board_state']);
    if (_lastRoomState != stateJson &&
        stateJson != _lastSubmittedBoardState) {
      _screenGeneration++;
    }
    _lastRoomState = stateJson;
    setState(() {
      _room = Map<String, dynamic>.from(updatedRoom);
      _error = null;
    });
    _loadOpponent();
  }

  String? _lastSubmittedBoardState;

  void _submitState(GameState game, List<int> dice, bool turnActive) {
    if (_room['current_turn'] != _localSide.name) return;
    if (_encodeJson(game.toJson()) == _encodeJson(_room['board_state']) &&
        _encodeJson(dice) == _encodeJson(_room['dice'])) {
      return;
    }
    final encoded = _encodeJson({
      'game': game.toJson(),
      'dice': dice,
      'turnActive': turnActive,
    });
    if (encoded == _lastSubmittedState) return;
    _lastSubmittedState = encoded;
    _lastSubmittedBoardState = _encodeJson(game.toJson());
    _pendingGame = game;
    _pendingDice = List<int>.unmodifiable(dice);
    _pendingTurnActive = turnActive;
    _pendingSubmissionKey = encoded;
    if (mounted) setState(() => _error = null);
    _writeQueue = _writeQueue.then((_) async {
      try {
        await widget.service.submitGameState(
          gameId: _gameId,
          game: game,
          dice: dice,
        );
        if (_pendingSubmissionKey == encoded && mounted) {
          setState(() {
            _pendingGame = null;
            _pendingDice = null;
            _pendingSubmissionKey = null;
            _error = null;
          });
        }
      } catch (error) {
        if (_pendingSubmissionKey == encoded && mounted) {
          _lastSubmittedState = null;
          _lastSubmittedBoardState = null;
          setState(() => _error = 'Не удалось синхронизировать ход: $error');
        }
      }
    });
  }

  void _retryPendingSubmission() {
    final game = _pendingGame;
    final dice = _pendingDice;
    if (game == null || dice == null) return;
    _lastSubmittedState = null;
    _lastSubmittedBoardState = null;
    _submitState(game, dice, _pendingTurnActive);
  }

  Future<void> _claimTimeout() async {
    if (_timeoutSubmitted || _room['status'] != 'playing') return;
    _timeoutSubmitted = true;
    final winnerId = _room['current_turn'] == 'white'
        ? _room['black_player_id'] as String?
        : _room['white_player_id'] as String?;
    if (winnerId == null) return;
    try {
      await widget.service.claimTimeout(gameId: _gameId, winnerId: winnerId);
      _timeoutRetryAvailable = false;
      if (mounted) setState(() => _error = null);
    } catch (error) {
      if (mounted) {
        setState(() {
          _timeoutSubmitted = false;
          _timeoutRetryAvailable = true;
          _error = 'Не удалось зафиксировать окончание времени: $error';
        });
      }
    }
  }

  void _retryTimeout() {
    _timeoutRetryAvailable = false;
    _timeoutSubmitted = false;
    unawaited(_claimTimeout());
  }

  @override
  Widget build(BuildContext context) {
    final status = _room['status'] as String;
    if (status == 'waiting') {
      return Scaffold(
        appBar: AppBar(title: const Text('Ожидание соперника')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 22),
                  const Text('Передайте сопернику код комнаты'),
                  const SizedBox(height: 10),
                  SelectableText(
                    _room['code'] as String,
                    key: const Key('online-room-code-display'),
                    style: Theme.of(context).textTheme.displayMedium,
                  ),
                  Text('Время на ход: ${_room['turn_duration_sec']} сек.'),
                  if (_error != null) Text(_error!),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (status == 'finished') {
      final won = _room['winner_id'] == _localId;
      final reason = _room['win_reason'] == 'timeout'
          ? 'Время соперника истекло'
          : 'Победа по правилам';
      return Scaffold(
        appBar: AppBar(title: const Text('Игра завершена')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                won ? Icons.emoji_events : Icons.flag,
                size: 64,
                color: const Color(0xFFB88A42),
              ),
              const SizedBox(height: 12),
              Text(won ? 'Вы победили!' : 'Вы проиграли',
                  style: Theme.of(context).textTheme.headlineSmall),
              Text(reason),
              const SizedBox(height: 12),
              Text('Комната ${_room['code']}'),
            ],
          ),
        ),
      );
    }

    final boardState = _room['board_state'];
    if (boardState is! Map<String, dynamic>) {
      return const Scaffold(
        body: Center(child: Text('Сервер вернул неверное состояние игры.')),
      );
    }
    final game = GameState.fromJson(boardState);
    final diceData = _room['dice'];
    final dice = diceData is List
        ? diceData.whereType<int>().toList(growable: false)
        : const <int>[];
    final turnData = boardState['turn'];
    final activeTurn = turnData != null;
    final deadline = _room['turn_deadline'] is String
        ? DateTime.tryParse(_room['turn_deadline'] as String)
        : null;
    final opponentName = _opponent?['username'] as String? ?? 'Соперник';
    final opponentRating = _opponent?['elo_rating'] as int?;

    return Stack(
      children: [
        GameScreen(
          key: ValueKey(_screenGeneration),
          initialState: game,
          initialDiceValues: dice,
          initialTurnActive: activeTurn,
          onlinePlayerSide: _localSide,
          onlineGameCode: _room['code'] as String,
          onlineLocalName: widget.localProfile['username'] as String,
          onlineLocalRating: widget.localProfile['elo_rating'] as int,
          onlineOpponentName: opponentName,
          onlineOpponentRating: opponentRating,
          onlineTurnDeadline: deadline,
          onOnlineStateChanged: _submitState,
          onOnlineTimeout: _claimTimeout,
        ),
        if (_error != null)
          Positioned(
            left: 16,
            right: 16,
            top: MediaQuery.paddingOf(context).top + 8,
            child: Material(
              color: Colors.red.shade800,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.white),
                      textAlign: TextAlign.center,
                    ),
                    if (_pendingGame != null)
                      TextButton(
                        onPressed: _retryPendingSubmission,
                        child: const Text(
                          'Повторить синхронизацию',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                    if (_timeoutRetryAvailable)
                      TextButton(
                        onPressed: _retryTimeout,
                        child: const Text(
                          'Повторить проверку времени',
                          style: TextStyle(color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
