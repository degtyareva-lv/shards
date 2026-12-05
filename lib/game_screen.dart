import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'app_theme.dart';
import 'board_style.dart';
import 'expert_bot_stats.dart';
import 'logic/board.dart';
import 'logic/bot.dart';
import 'logic/dice.dart';
import 'logic/game.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'saved_match.dart';
import 'stack_display_style.dart';
import 'sound_effects.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    this.initialState,
    this.initialDiceValues = const [],
    this.initialTurnActive = false,
    this.random,
    this.trainingMode = false,
    this.soundPlayer,
    this.boardStyle = BoardStyle.offlineClassic,
    this.shardStyle = ShardStyle.classicHexagon,
    this.shardColorScheme = ShardColorScheme.classic,
    this.stackDisplayStyle = StackDisplayStyle.count,
    this.soundsEnabled = true,
    this.botDifficulty,
    this.botSide = PlayerSide.black,
    this.expertBotStats,
    this.onMatchChanged,
    this.onlinePlayerSide,
    this.onlineGameCode,
    this.onlineLocalName,
    this.onlineLocalRating,
    this.onlineOpponentName,
    this.onlineOpponentRating,
    this.onlineTurnDeadline,
    this.onOnlineStateChanged,
    this.onOnlineTimeout,
  });

  final GameState? initialState;
  final List<int> initialDiceValues;
  final bool initialTurnActive;
  final math.Random? random;
  final bool trainingMode;
  final GameSoundPlayer? soundPlayer;
  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool soundsEnabled;
  final BotDifficulty? botDifficulty;
  final PlayerSide botSide;
  final ExpertBotStats? expertBotStats;
  final ValueChanged<SavedMatch?>? onMatchChanged;
  final PlayerSide? onlinePlayerSide;
  final String? onlineGameCode;
  final String? onlineLocalName;
  final int? onlineLocalRating;
  final String? onlineOpponentName;
  final int? onlineOpponentRating;
  final DateTime? onlineTurnDeadline;
  final void Function(GameState game, List<int> dice, bool turnActive)?
  onOnlineStateChanged;
  final VoidCallback? onOnlineTimeout;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with TickerProviderStateMixin {
  static const _botInterMovePause = Duration(seconds: 2);

  late GameState _game;
  late PlayerSide _botSide;
  GameState? _undoGame;
  List<int>? _undoDiceValues;
  int? _undoHistoryLength;
  final List<_GameHistoryEntry> _history = [];
  late final GameSoundPlayer _soundPlayer;
  late final bool _ownsSoundPlayer;
  late final math.Random _random;
  List<int> _diceValues = const [];
  int? _selectedShardId;
  bool _turnActive = false;
  bool _placementMode = false;
  bool _diceRolling = false;
  bool _diceSettling = false;
  bool _pendingBonusRoll = false;
  bool _winnerSoundPlayed = false;
  List<int> _pendingDiceValues = const [];
  _ShardFlight? _shardFlight;
  _CaptureFlip? _pendingCaptureFlip;
  _CaptureFlip? _captureFlip;
  final List<Cell> _selectedPlacements = [];
  late final AnimationController _movementController;
  late final AnimationController _captureController;
  late final AnimationController _diceController;
  late final TransformationController _boardTransform;
  Timer? _botStartTimer;
  Timer? _diceFinishTimer;
  Timer? _diceSettlingTimer;
  Timer? _noReserveSpaceTimer;
  Timer? _onlineClockTimer;
  DateTime? _onlineDeadline;
  Duration? _onlineTimeRemaining;
  bool _onlineTimeoutCalled = false;
  bool _expertMatchHasProgress = false;
  bool _expertUndoAvailable = false;
  bool _expertResultRecorded = false;
  bool _expertBonusAwardedInMatch = false;
  String? _noReserveSpaceNotice;
  bool _botTurnScheduled = false;
  bool _botTurnRunning = false;
  int _botGeneration = 0;
  String? _botError;
  Completer<void>? _diceAnimationCompleter;

  bool get _animationInProgress =>
      _diceRolling ||
      _diceSettling ||
      _shardFlight != null ||
      _captureFlip != null;

  bool get _isBotTurn =>
      widget.botDifficulty != null && _game.currentPlayer == _botSide;

  bool get _isExperiencedBotGame =>
      widget.botDifficulty == BotDifficulty.experienced;

  bool get _inputBlocked =>
      _isBotTurn ||
      (widget.onlinePlayerSide != null &&
          _game.currentPlayer != widget.onlinePlayerSide);

  PlayerSide get _playerSide => _botSide.opponent;

  bool get _whiteAtBottom =>
      widget.trainingMode ||
      widget.onlinePlayerSide == PlayerSide.white ||
      (widget.botDifficulty != null && _botSide == PlayerSide.black);

  @override
  void initState() {
    super.initState();
    _ownsSoundPlayer = widget.soundPlayer == null;
    _soundPlayer = widget.soundPlayer ?? createDefaultGameSoundPlayer();
    _random = widget.random ?? math.Random();
    _botSide = widget.botSide;
    _game = widget.initialState ?? GameState.newGame();
    _expertMatchHasProgress =
        _isExperiencedBotGame &&
        widget.initialState != null &&
        jsonEncode(widget.initialState!.toJson()) !=
            jsonEncode(GameState.newGame().toJson());
    _onlineDeadline = widget.onlineTurnDeadline;
    _history.add(_GameHistoryEntry(game: _game, description: 'Начало партии'));
    _diceValues = List.unmodifiable(widget.initialDiceValues);
    _turnActive = widget.initialTurnActive;
    _boardTransform = TransformationController();
    _diceController = AnimationController(vsync: this)
      ..addStatusListener(_onDiceRollStatus);
    _movementController = AnimationController(vsync: this)
      ..addStatusListener(_onMovementStatus);
    _captureController = AnimationController(vsync: this)
      ..addStatusListener(_onCaptureStatus);
    _updateOnlineClock();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _emitSavedMatch();
        if (_turnActive) {
          _afterMoveAvailabilityCheck();
        }
        if (_isBotTurn && _turnActive) {
          unawaited(_runBotTurn(_botGeneration));
        } else {
          _scheduleBotTurn();
        }
      }
    });
  }

  @override
  void didUpdateWidget(covariant GameScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.onlineTurnDeadline != widget.onlineTurnDeadline) {
      _onlineDeadline = widget.onlineTurnDeadline;
      _onlineTimeoutCalled = false;
      _updateOnlineClock();
    }
  }

  void _updateOnlineClock() {
    _onlineClockTimer?.cancel();
    final deadline = _onlineDeadline;
    if (widget.onlinePlayerSide == null || deadline == null) {
      _onlineTimeRemaining = null;
      return;
    }
    void update() {
      if (!mounted) return;
      final remaining = deadline.difference(DateTime.now());
      setState(
        () => _onlineTimeRemaining = remaining.isNegative
            ? Duration.zero
            : remaining,
      );
      if (remaining <= Duration.zero &&
          _game.currentPlayer != widget.onlinePlayerSide &&
          !_onlineTimeoutCalled) {
        _onlineTimeoutCalled = true;
        widget.onOnlineTimeout?.call();
      }
    }

    update();
    _onlineClockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => update(),
    );
  }

  void _onDiceRollStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    _finishDiceAnimation();
  }

  void _finishDiceAnimation() {
    if (!_diceRolling || !mounted) {
      return;
    }
    _diceFinishTimer?.cancel();
    _diceFinishTimer = null;
    _diceSettlingTimer?.cancel();
    _diceController.stop();
    _diceController.value = 0;

    setState(() {
      if (_pendingBonusRoll) {
        final bonus = _pendingDiceValues.single;
        _diceValues = [..._diceValues.take(2), bonus];
      } else {
        _diceValues = _pendingDiceValues;
      }
      _diceRolling = false;
      _diceSettling = true;
    });

    _diceSettlingTimer = Timer(
      const Duration(milliseconds: 500),
      _activateTurnAfterDicePause,
    );
  }

  void _activateTurnAfterDicePause() {
    if (!mounted || !_diceSettling) {
      return;
    }
    _diceSettlingTimer = null;

    final diceValues = List<int>.of(_pendingDiceValues);
    final bonusRoll = _pendingBonusRoll;
    setState(() {
      _diceSettling = false;
      if (bonusRoll) {
        _game = _game.rollBonus(diceValues.single);
      } else {
        _game = _game.beginTurn(dieOne: diceValues[0], dieTwo: diceValues[1]);
        _turnActive = true;
      }
      _pendingDiceValues = const [];
      _pendingBonusRoll = false;
      _selectedShardId = null;
      _afterMoveAvailabilityCheck();
    });

    final diceAnimationCompleter = _diceAnimationCompleter;
    _diceAnimationCompleter = null;
    if (diceAnimationCompleter != null && !diceAnimationCompleter.isCompleted) {
      diceAnimationCompleter.complete();
    }
    _emitSavedMatch();
    if (_isBotTurn && _turnActive) {
      unawaited(_runBotTurn(_botGeneration));
    }
  }

  void _onMovementStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    final pendingCapture = _pendingCaptureFlip;
    setState(() {
      _shardFlight = null;
      _pendingCaptureFlip = null;
      if (pendingCapture != null) {
        _captureFlip = pendingCapture;
      } else {
        _afterMoveAvailabilityCheck();
      }
    });
    if (pendingCapture != null) {
      _playSound(GameSound.capture);
      _captureController
        ..duration = const Duration(milliseconds: 460)
        ..forward(from: 0);
    } else {
      _playVictorySoundIfNeeded();
    }
  }

  void _onCaptureStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) {
      return;
    }
    setState(() {
      _captureFlip = null;
      _afterMoveAvailabilityCheck();
    });
    _playVictorySoundIfNeeded();
  }

  @override
  void dispose() {
    _recordExpertAbandonedGame();
    _botStartTimer?.cancel();
    _diceFinishTimer?.cancel();
    _diceSettlingTimer?.cancel();
    _noReserveSpaceTimer?.cancel();
    _onlineClockTimer?.cancel();
    _botGeneration++;
    _diceController.dispose();
    _movementController.dispose();
    _captureController.dispose();
    _boardTransform.dispose();
    if (_ownsSoundPlayer) {
      _soundPlayer.dispose();
    }
    super.dispose();
  }

  List<LegalMove> get _selectedMoves => _game.legalMoves
      .where((move) => move.shardId == _selectedShardId)
      .toList(growable: false);

  void _playSound(GameSound sound) {
    if (widget.soundsEnabled) {
      _soundPlayer.play(sound);
    }
  }

  void _emitSavedMatch() {
    _recordExpertResultIfNeeded();
    widget.onOnlineStateChanged?.call(_game, _diceValues, _turnActive);
    final onMatchChanged = widget.onMatchChanged;
    if (onMatchChanged == null) {
      return;
    }
    if (_game.winner != null) {
      onMatchChanged(null);
      return;
    }
    onMatchChanged(
      SavedMatch(
        game: _game,
        boardStyle: widget.boardStyle,
        shardStyle: widget.shardStyle,
        shardColorScheme: widget.shardColorScheme,
        stackDisplayStyle: widget.stackDisplayStyle,
        soundsEnabled: widget.soundsEnabled,
        turnActive: _turnActive,
        diceValues: _diceValues,
        botDifficulty: widget.botDifficulty,
        botSide: _botSide,
        trainingMode: widget.trainingMode,
      ),
    );
  }

  void _recordExpertResultIfNeeded() {
    final winner = _game.winner;
    final stats = widget.expertBotStats;
    if (!_isExperiencedBotGame ||
        !_expertMatchHasProgress ||
        _expertResultRecorded ||
        winner == null ||
        stats == null) {
      return;
    }

    _expertResultRecorded = true;
    if (winner == _playerSide) {
      unawaited(_recordExpertWin(stats));
    } else {
      unawaited(_recordExpertLoss(stats));
    }
  }

  Future<void> _recordExpertWin(ExpertBotStats stats) async {
    try {
      final bonusAwarded = await stats.recordWin();
      if (mounted && bonusAwarded) {
        setState(() => _expertBonusAwardedInMatch = true);
      }
    } catch (error, stackTrace) {
      _reportExpertStatsError(error, stackTrace);
    }
  }

  Future<void> _recordExpertLoss(ExpertBotStats stats) async {
    try {
      await stats.recordLoss();
    } catch (error, stackTrace) {
      _reportExpertStatsError(error, stackTrace);
    }
  }

  void _recordExpertAbandonedGame() {
    final stats = widget.expertBotStats;
    if (!_isExperiencedBotGame ||
        !_expertMatchHasProgress ||
        _expertResultRecorded ||
        stats == null) {
      return;
    }
    _expertResultRecorded = true;
    unawaited(_recordExpertLoss(stats));
  }

  void _reportExpertStatsError(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'expert bot statistics',
        context: ErrorDescription(
          'while updating persistent player statistics',
        ),
      ),
    );
  }

  bool _isCurrentBotTurn(int generation) =>
      mounted && generation == _botGeneration && _isBotTurn;

  void _scheduleBotTurn() {
    if (!_isBotTurn ||
        _turnActive ||
        _animationInProgress ||
        _game.winner != null ||
        _botTurnScheduled ||
        _botTurnRunning) {
      return;
    }

    _botTurnScheduled = true;
    final generation = ++_botGeneration;
    _botStartTimer = Timer(const Duration(milliseconds: 450), () {
      _botStartTimer = null;
      if (!_isCurrentBotTurn(generation)) {
        return;
      }
      _botTurnScheduled = false;
      _rollDice(botInitiated: true);
    });
  }

  Future<void> _runBotTurn(int generation) async {
    if (!_isCurrentBotTurn(generation) || _botTurnRunning) {
      return;
    }

    _botTurnRunning = true;
    try {
      final difficulty = widget.botDifficulty!;
      final plan = BotPlanner.planTurn(
        turnState: _game,
        dice: List.unmodifiable(_diceValues.take(2)),
        difficulty: difficulty,
        random: _random,
      );
      await Future<void>.delayed(
        Duration(milliseconds: difficulty == BotDifficulty.novice ? 280 : 450),
      );
      if (!_isCurrentBotTurn(generation)) {
        return;
      }

      var bonusRolled = false;
      if (_game.mustPlayBonus && plan.bonusDie != null) {
        _rollBotBonus(plan.bonusDie!);
        bonusRolled = true;
        await _waitForDiceAnimation();
        if (!_isCurrentBotTurn(generation)) {
          return;
        }
      }

      for (var index = 0; index < plan.moves.length; index++) {
        if (!_isCurrentBotTurn(generation)) {
          return;
        }
        if (index == 2 && !bonusRolled) {
          final bonusDie = plan.bonusDie;
          if (bonusDie == null) {
            throw StateError('The bot plan is missing its bonus die.');
          }
          _rollBotBonus(bonusDie);
          bonusRolled = true;
          await _waitForDiceAnimation();
          if (!_isCurrentBotTurn(generation)) {
            return;
          }
        }

        final move = plan.moves[index];
        if (!_game.legalMoves.any(
          (legal) =>
              legal.shardId == move.shardId &&
              legal.direction == move.direction &&
              legal.distance == move.distance,
        )) {
          throw StateError('The bot selected a move that is no longer legal.');
        }
        final capturedCount = _game
            .at(move.destination)
            .where((shard) => shard.owner == _game.currentPlayer.opponent)
            .length;
        _makeMove(move);
        final moveDuration = 110 + move.distance * 65;
        final captureDuration = capturedCount > 0 ? 460 : 0;
        final interMovePause = index < plan.moves.length - 1
            ? _botInterMovePause
            : Duration.zero;
        await Future<void>.delayed(
          Duration(milliseconds: moveDuration + captureDuration + 140) +
              interMovePause,
        );
        if (!_isCurrentBotTurn(generation)) {
          return;
        }
        if (_game.winner != null) {
          _playVictorySoundIfNeeded();
          return;
        }

        if (index == 1 && plan.bonusDie != null) {
          _rollBotBonus(plan.bonusDie!);
          bonusRolled = true;
          await _waitForDiceAnimation();
          if (!_isCurrentBotTurn(generation)) {
            return;
          }
        }
      }

      if (!_isCurrentBotTurn(generation) || _game.winner != null) {
        return;
      }
      if (_turnActive) {
        if (_game.legalMoves.isNotEmpty || _game.mustPlayBonus) {
          throw StateError('The bot plan ended before the turn was complete.');
        }
        _completeBotTurn(plan.reservePlacements);
      }
    } catch (error, stackTrace) {
      if (mounted && generation == _botGeneration) {
        setState(() {
          _botError = 'Не удалось выполнить ход бота. Начните новую партию.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'game bot',
        ),
      );
    } finally {
      if (generation == _botGeneration) {
        _botTurnRunning = false;
      }
    }
  }

  void _rollBotBonus(int bonus) {
    if (!_isBotTurn ||
        !_game.canRollBonus ||
        _animationInProgress ||
        !_turnActive) {
      throw StateError('The bot bonus roll is not available now.');
    }

    _playSound(GameSound.diceRoll);
    setState(() {
      _diceRolling = true;
      _pendingDiceValues = [bonus];
      _pendingBonusRoll = true;
    });
    _diceAnimationCompleter = Completer<void>();
    _diceController
      ..duration = diceRollDuration
      ..forward(from: 0);
    _scheduleDiceFinishFallback();
  }

  void _scheduleDiceFinishFallback() {
    _diceFinishTimer?.cancel();
    _diceFinishTimer = Timer(
      diceRollDuration + const Duration(milliseconds: 50),
      () {
        _finishDiceAnimation();
      },
    );
  }

  Future<void> _waitForDiceAnimation() async {
    final completer = _diceAnimationCompleter;
    if (completer != null) {
      await completer.future;
    }
  }

  void _completeBotTurn(List<Cell> reservePlacements) {
    if (_noReserveSpaceNotice != null) {
      return;
    }
    if (_game.winner != null ||
        _game.legalMoves.isNotEmpty ||
        _game.mustPlayBonus) {
      throw StateError('The bot cannot complete this turn yet.');
    }

    final completedSide = _game.currentPlayer;
    setState(() {
      _game = _game.completeTurn(reservePlacements: reservePlacements);
      _diceValues = List.unmodifiable(_diceValues.take(2));
      _turnActive = false;
      _placementMode = false;
      _selectedShardId = null;
      _selectedPlacements.clear();
    });
    _recordHistory('${_sideName(completedSide)} завершили ход');
    _emitSavedMatch();
    _scheduleBotTurn();
  }

  int get _placementCount {
    final freeCells = Board.cellsInRow(Board.homeRow(_game.currentPlayer))
        .where((cell) => !_game.stacks.containsKey(cell))
        .length;
    return math.min(_game.pendingReserveCount, freeCells);
  }

  bool get _hasUnavailableTrainingShards =>
      widget.trainingMode &&
      _game.stacks.values
          .expand((stack) => stack)
          .any(
            (shard) =>
                _game.isFrozen(shard.id) || _game.hasMovedThisTurn(shard.id),
          );

  String get _turnPhaseLabel {
    if (_game.winner != null) return 'Партия завершена';
    if (_diceRolling) return 'Бросок кубиков';
    if (_diceSettling) return 'Кубики остановились';
    if (_placementMode) return 'Выставление шардов из резерва';
    if (_turnActive && _game.mustPlayBonus) return 'Обязательный третий ход';
    if (_turnActive && _game.legalMoves.isEmpty && _game.canRollBonus) {
      return 'Доступен бонусный бросок';
    }
    if (_turnActive &&
        _game.legalMoves.isEmpty &&
        _game.pendingReserveCount > 0) {
      return 'Выставление шардов из резерва';
    }
    if (_turnActive && _game.legalMoves.isNotEmpty) {
      return _selectedShardId == null
          ? 'Выберите свой шард'
          : 'Выберите подсвеченную ячейку';
    }
    if (_isBotTurn) return 'Ход бота';
    if (widget.onlinePlayerSide != null && _inputBlocked) {
      return 'Ход соперника';
    }
    return 'Ожидание броска кубиков';
  }

  void _startNewGame() {
    if (widget.botDifficulty != null) {
      final nextBotSide = _random.nextBool()
          ? PlayerSide.white
          : PlayerSide.black;
      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Жребий перед новой партией'),
          content: Text('Вы играете ${_sideLabel(nextBotSide.opponent)}.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Отмена'),
            ),
            FilledButton(
              key: const Key('confirm-bot-new-game'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _resetGame(botSide: nextBotSide);
              },
              child: const Text('Начать партию'),
            ),
          ],
        ),
      );
      return;
    }

    _resetGame();
  }

  void _resetGame({PlayerSide? botSide}) {
    _recordExpertAbandonedGame();
    _botStartTimer?.cancel();
    _diceFinishTimer?.cancel();
    _diceFinishTimer = null;
    _diceSettlingTimer?.cancel();
    _diceSettlingTimer = null;
    _noReserveSpaceTimer?.cancel();
    _noReserveSpaceTimer = null;
    _botStartTimer = null;
    _botGeneration++;
    _botTurnScheduled = false;
    _botTurnRunning = false;
    _diceController.stop();
    _diceController.value = 0;
    _movementController.stop();
    _captureController.stop();
    setState(() {
      if (botSide != null) {
        _botSide = botSide;
      }
      _game = GameState.newGame();
      _history
        ..clear()
        ..add(_GameHistoryEntry(game: _game, description: 'Начало партии'));
      _undoGame = null;
      _undoDiceValues = null;
      _undoHistoryLength = null;
      _diceValues = const [];
      _selectedShardId = null;
      _turnActive = false;
      _placementMode = false;
      _diceRolling = false;
      _diceSettling = false;
      _pendingBonusRoll = false;
      _pendingDiceValues = const [];
      _shardFlight = null;
      _pendingCaptureFlip = null;
      _captureFlip = null;
      _winnerSoundPlayed = false;
      _expertMatchHasProgress = false;
      _expertUndoAvailable = false;
      _expertResultRecorded = false;
      _expertBonusAwardedInMatch = false;
      _botError = null;
      _noReserveSpaceNotice = null;
      _selectedPlacements.clear();
    });
    _emitSavedMatch();
    _scheduleBotTurn();
  }

  void _rollDice({bool botInitiated = false}) {
    if (_game.winner != null ||
        _turnActive ||
        _diceRolling ||
        _diceSettling ||
        (!botInitiated && _inputBlocked) ||
        (botInitiated != _isBotTurn)) {
      return;
    }

    final values = Dice.rollTwo(random: _random);
    _playSound(GameSound.diceRoll);
    setState(() {
      if (!botInitiated) {
        if (_isExperiencedBotGame) {
          _expertUndoAvailable = false;
        }
        if (widget.trainingMode || widget.botDifficulty != null) {
          _undoGame = _game;
          _undoDiceValues = const [];
          _undoHistoryLength = _history.length;
        } else {
          _undoGame = null;
          _undoDiceValues = null;
          _undoHistoryLength = null;
        }
      }
      _diceRolling = true;
      _pendingDiceValues = values;
      _pendingBonusRoll = false;
    });
    _diceController
      ..duration = diceRollDuration
      ..forward(from: 0);
    _scheduleDiceFinishFallback();
  }

  void _rollBonus() {
    if (_inputBlocked || !_game.canRollBonus || _animationInProgress) {
      return;
    }

    final bonus = Dice.rollOne(random: _random);
    _playSound(GameSound.diceRoll);
    setState(() {
      _diceRolling = true;
      _pendingDiceValues = [bonus];
      _pendingBonusRoll = true;
    });
    _diceController
      ..duration = diceRollDuration
      ..forward(from: 0);
    _scheduleDiceFinishFallback();
  }

  void _handleCellTap(Cell cell) {
    if (_inputBlocked || _animationInProgress) {
      return;
    }
    if (_placementMode) {
      _selectReserveCell(cell);
      return;
    }
    if (!_turnActive || _game.winner != null) {
      return;
    }

    final targetMoves = _selectedMoves
        .where((move) => move.destination == cell)
        .toList(growable: false);
    if (targetMoves.isNotEmpty) {
      _makeMove(targetMoves.first);
      return;
    }

    final movableShard = _game
        .at(cell)
        .where((shard) => shard.owner == _game.currentPlayer)
        .map((shard) => shard.id)
        .firstWhere(
          (shardId) => _game.legalMoves.any((move) => move.shardId == shardId),
          orElse: () => -1,
        );
    if (movableShard != -1 && movableShard == _selectedShardId) {
      setState(() {
        _selectedShardId = null;
      });
      return;
    }
    if (movableShard != -1) {
      _playSound(GameSound.shardSelect);
    }
    setState(() {
      _selectedShardId = movableShard == -1 ? null : movableShard;
    });
  }

  void _changeBoardZoom(double factor) {
    final currentScale = _boardTransform.value.getMaxScaleOnAxis();
    final nextScale = (currentScale * factor).clamp(0.8, 2.6);
    _boardTransform.value = Matrix4.identity()
      ..scaleByDouble(nextScale, nextScale, 1, 1);
  }

  void _makeMove(LegalMove move) {
    if (_animationInProgress) {
      return;
    }
    final movingShard = _game
        .at(move.source)
        .firstWhere((shard) => shard.id == move.shardId);
    final capturedShards = _game
        .at(move.destination)
        .where((shard) => shard.owner == _game.currentPlayer.opponent)
        .toList(growable: false);
    final previousGame = _game;
    final previousDiceValues = List<int>.of(_diceValues);
    _playSound(GameSound.move);
    final captureFlip = capturedShards.isEmpty
        ? null
        : _CaptureFlip(
            cell: move.destination,
            capturedShardIds: capturedShards.map((shard) => shard.id).toSet(),
            oldOwner: _game.currentPlayer.opponent,
            newOwner: _game.currentPlayer,
            finalStackSize: capturedShards.length + 1,
          );
    setState(() {
      _game = _game.move(
        shardId: move.shardId,
        direction: move.direction,
        distance: move.distance,
      );
      if (_isExperiencedBotGame) {
        _expertMatchHasProgress = true;
        if (previousGame.currentPlayer == _playerSide && _undoGame != null) {
          _expertUndoAvailable = true;
        }
      }
      if (widget.trainingMode) {
        _undoGame = previousGame;
        _undoDiceValues = previousDiceValues;
        _undoHistoryLength = _history.length;
      }
      _selectedShardId = null;
      _shardFlight = _ShardFlight(
        shard: movingShard,
        path: [move.source, ...move.path],
      );
      _pendingCaptureFlip = captureFlip;
    });
    _recordHistory(
      '${_sideName(previousGame.currentPlayer)}: '
      '(${move.source.row + 1}, ${move.source.column + 1}) → '
      '(${move.destination.row + 1}, ${move.destination.column + 1})',
    );
    _emitSavedMatch();
    _movementController
      ..duration = Duration(milliseconds: 110 + move.distance * 65)
      ..forward(from: 0);
  }

  bool _undoLastMove() {
    final previousGame = _undoGame;
    final previousDiceValues = _undoDiceValues;
    final previousHistoryLength = _undoHistoryLength;
    if ((!widget.trainingMode && widget.botDifficulty == null) ||
        previousGame == null ||
        _animationInProgress) {
      return false;
    }

    _movementController.stop();
    _captureController.stop();
    _noReserveSpaceTimer?.cancel();
    _noReserveSpaceTimer = null;
    setState(() {
      _game = previousGame;
      _undoGame = null;
      _undoDiceValues = null;
      if (previousDiceValues != null) {
        _diceValues = previousDiceValues;
      }
      _turnActive = widget.trainingMode;
      _placementMode = false;
      _diceRolling = false;
      _diceSettling = false;
      _pendingDiceValues = const [];
      _pendingBonusRoll = false;
      _selectedShardId = null;
      _shardFlight = null;
      _pendingCaptureFlip = null;
      _captureFlip = null;
      _winnerSoundPlayed = false;
      _expertUndoAvailable = false;
      _noReserveSpaceNotice = null;
      _selectedPlacements.clear();
      if (previousHistoryLength != null &&
          _history.length > previousHistoryLength) {
        _history.removeRange(previousHistoryLength, _history.length);
      }
      _undoHistoryLength = null;
    });
    _emitSavedMatch();
    return true;
  }

  void _undoExpertTurn() {
    final stats = widget.expertBotStats;
    if (stats == null ||
        stats.bonuses == 0 ||
        !_expertUndoAvailable ||
        _game.winner != null) {
      return;
    }
    if (_undoLastMove()) {
      unawaited(_spendExpertBonus(stats));
    }
  }

  Future<void> _spendExpertBonus(ExpertBotStats stats) async {
    try {
      await stats.spendBonus();
    } catch (error, stackTrace) {
      _reportExpertStatsError(error, stackTrace);
    }
  }

  void _recordHistory(String description) {
    _history.add(_GameHistoryEntry(game: _game, description: description));
    if (_history.length > 100) {
      _history.removeAt(0);
    }
  }

  void _showHistory() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('История партии'),
        content: SizedBox(
          width: 420,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: _history.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final entry = _history[index];
              return ListTile(
                dense: true,
                title: Text(entry.description),
                subtitle: Text(
                  'Белые: ${entry.game.shardCount(PlayerSide.white)} · '
                  'Чёрные: ${entry.game.shardCount(PlayerSide.black)} · '
                  'Резерв: ${entry.game.reserveCount}',
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  void _playVictorySoundIfNeeded() {
    if (_game.winner != null && !_winnerSoundPlayed) {
      _winnerSoundPlayed = true;
      _playSound(GameSound.victory);
    }
  }

  void _afterMoveAvailabilityCheck() {
    if (_game.winner != null) {
      _turnActive = false;
      _placementMode = false;
      return;
    }

    if (_game.legalMoves.isEmpty && !_game.canRollBonus) {
      if (_game.pendingReserveCount == 0) {
        _finishTurn();
      } else if (_placementCount == 0) {
        _showNoReserveSpaceAndFinish();
      }
    }
  }

  void _showNoReserveSpaceAndFinish() {
    _noReserveSpaceTimer?.cancel();
    setState(() {
      _noReserveSpaceNotice =
          'Нет свободных ячеек для выставления шарда из резерва.';
      _placementMode = false;
    });
    _noReserveSpaceTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) {
        return;
      }
      setState(() {
        _noReserveSpaceNotice = null;
      });
      _finishTurn();
    });
  }

  void _finishTurn() {
    _noReserveSpaceTimer?.cancel();
    _noReserveSpaceTimer = null;
    if (_game.winner != null) {
      _turnActive = false;
      return;
    }

    final completedSide = _game.currentPlayer;
    _game = _game.completeTurn();
    _turnActive = false;
    _placementMode = false;
    _selectedShardId = null;
    _selectedPlacements.clear();
    _recordHistory('${_sideName(completedSide)} завершили ход');
    _emitSavedMatch();
    _scheduleBotTurn();
  }

  void _beginReservePlacement() {
    if (_inputBlocked ||
        !_turnActive ||
        _animationInProgress ||
        _game.pendingReserveCount == 0 ||
        _game.legalMoves.isNotEmpty ||
        _game.mustPlayBonus) {
      return;
    }
    setState(() {
      if (_placementCount == 0) {
        final completedSide = _game.currentPlayer;
        _game = _game.completeTurn();
        _turnActive = false;
        _recordHistory('${_sideName(completedSide)} завершили ход');
        return;
      }
      _placementMode = true;
      _selectedPlacements.clear();
    });
    _emitSavedMatch();
  }

  void _selectReserveCell(Cell cell) {
    final homeRow = Board.homeRow(_game.currentPlayer);
    if (_inputBlocked ||
        cell.row != homeRow ||
        _game.stacks.containsKey(cell) ||
        _selectedPlacements.contains(cell)) {
      return;
    }
    _playSound(GameSound.reservePlacement);
    setState(() {
      _selectedPlacements.add(cell);
      if (_selectedPlacements.length == _placementCount) {
        _game = _game.completeTurn(
          reservePlacements: List.unmodifiable(_selectedPlacements),
        );
        _turnActive = false;
        _placementMode = false;
        _selectedShardId = null;
        _selectedPlacements.clear();
      }
    });
    if (!_turnActive) {
      _recordHistory(
        '${_sideName(_game.currentPlayer.opponent)} выставили шарды',
      );
      _emitSavedMatch();
      _scheduleBotTurn();
    }
  }

  @override
  Widget build(BuildContext context) {
    final winner = _animationInProgress ? null : _game.winner;
    final isWhite = _game.currentPlayer == PlayerSide.white;
    final legalDestinations = _selectedMoves
        .map((move) => move.destination)
        .toSet();

    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        key: const Key('game-screen-scaffold'),
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(winner, isWhite),
              if (widget.onlinePlayerSide != null) _buildOnlineInfo(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final size = Size(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return Stack(
                        children: [
                          Positioned.fill(
                            child: ClipRect(
                              child: InteractiveViewer(
                                key: const Key('board-zoom-view'),
                                transformationController: _boardTransform,
                                constrained: false,
                                minScale: 0.8,
                                maxScale: 2.6,
                                boundaryMargin: EdgeInsets.all(
                                  size.longestSide,
                                ),
                                child: SizedBox(
                                  width: size.width,
                                  height: size.height,
                                  child: GestureDetector(
                                    key: const Key('game-board'),
                                    behavior: HitTestBehavior.opaque,
                                    onTapDown: (details) {
                                      final cell = _BoardMetrics(
                                        size,
                                        whiteAtBottom: _whiteAtBottom,
                                      ).cellAt(details.localPosition);
                                      if (cell != null) {
                                        _handleCellTap(cell);
                                      }
                                    },
                                    child: AnimatedBuilder(
                                      animation: Listenable.merge([
                                        _movementController,
                                        _captureController,
                                      ]),
                                      builder: (context, child) => CustomPaint(
                                        key: Key(
                                          _whiteAtBottom
                                              ? 'board-white-at-bottom'
                                              : 'board-black-at-bottom',
                                        ),
                                        size: size,
                                        painter: _BoardPainter(
                                          game: _game,
                                          onCellTap: _handleCellTap,
                                          cellInputEnabled:
                                              !_inputBlocked &&
                                              !_animationInProgress &&
                                              (_turnActive || _placementMode) &&
                                              _game.winner == null,
                                          boardStyle: widget.boardStyle,
                                          shardStyle: widget.shardStyle,
                                          shardColorScheme:
                                              widget.shardColorScheme,
                                          stackDisplayStyle:
                                              widget.stackDisplayStyle,
                                          trainingMode: widget.trainingMode,
                                          whiteAtBottom: _whiteAtBottom,
                                          selectedShardId: _selectedShardId,
                                          destinations: legalDestinations,
                                          selectedPlacements:
                                              _selectedPlacements.toSet(),
                                          placementMode: _placementMode,
                                          flight: _shardFlight,
                                          pendingCapture: _pendingCaptureFlip,
                                          captureFlip: _captureFlip,
                                          flightProgress: Curves.easeInOutCubic
                                              .transform(
                                                _movementController.value,
                                              ),
                                          captureProgress: Curves.easeInOut
                                              .transform(
                                                _captureController.value,
                                              ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Material(
                              color: AppColors.surface.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(14),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Увеличить поле',
                                    onPressed: () => _changeBoardZoom(1.2),
                                    icon: const Icon(Icons.zoom_in),
                                  ),
                                  IconButton(
                                    tooltip: 'Уменьшить поле',
                                    onPressed: () => _changeBoardZoom(0.83),
                                    icon: const Icon(Icons.zoom_out),
                                  ),
                                  IconButton(
                                    key: const Key('reset-board-zoom'),
                                    tooltip: 'Сбросить масштаб поля',
                                    onPressed: () => _boardTransform.value =
                                        Matrix4.identity(),
                                    icon: const Icon(Icons.center_focus_strong),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              _buildControls(winner),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOnlineInfo() {
    final remaining = _onlineTimeRemaining;
    final seconds = remaining?.inSeconds;
    final clockText = seconds == null
        ? '--:--'
        : '${(seconds ~/ 60).toString().padLeft(2, '0')}:'
              '${(seconds % 60).toString().padLeft(2, '0')}';
    final isLocalTurn = _game.currentPlayer == widget.onlinePlayerSide;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      color: AppColors.surface,
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${widget.onlineLocalName ?? 'Вы'} · '
              '${widget.onlineLocalRating ?? 1000} Elo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isLocalTurn
                    ? AppColors.accentText
                    : AppColors.textSecondary,
                fontWeight: isLocalTurn ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
          Column(
            children: [
              const Text('КОМНАТА', style: TextStyle(fontSize: 9)),
              Text(
                widget.onlineGameCode ?? '',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              clockText,
              key: const Key('online-turn-countdown'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: remaining == Duration.zero ? AppColors.error : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '${widget.onlineOpponentName ?? 'Соперник'} · '
              '${widget.onlineOpponentRating ?? '—'} Elo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: !isLocalTurn
                    ? AppColors.accentText
                    : AppColors.textSecondary,
                fontWeight: !isLocalTurn ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(PlayerSide? winner, bool isWhite) {
    final compact = MediaQuery.sizeOf(context).width < 400;
    final side = winner ?? _game.currentPlayer;
    final label = switch (side) {
      PlayerSide.white => 'Белые',
      PlayerSide.black => 'Чёрные',
    };
    final playerLabel = winner != null
        ? (compact ? label : 'Победили: $label')
        : _isBotTurn
        ? compact
              ? 'Ход бота'
              : 'Ход бота: $label'
        : compact
        ? 'Ход ${isWhite ? 'белых' : 'чёрных'}'
        : 'Ход: $label';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
      child: Row(
        children: [
          IconButton(
            key: const Key('back-to-menu'),
            tooltip: 'В меню',
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          const Icon(Icons.hexagon, color: AppColors.accent, size: 30),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ШАРДЫ',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                if (widget.trainingMode)
                  const Text(
                    'ТРЕНИРОВКА',
                    style: TextStyle(
                      color: AppColors.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                if (widget.botDifficulty case final difficulty?)
                  Text(
                    'БОТ · ${difficulty.label.toUpperCase()}',
                    key: const Key('bot-difficulty-indicator'),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                if (widget.botDifficulty != null)
                  Text(
                    'ВЫ · ${_sideName(_playerSide).toUpperCase()}',
                    key: const Key('bot-player-color'),
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
              ],
            ),
          ),
          _PlayerBadge(
            label: playerLabel,
            white: winner == null ? isWhite : winner == PlayerSide.white,
            compact: compact,
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const Key('new-game'),
            tooltip: widget.onlinePlayerSide == null
                ? 'Новая партия'
                : 'Нельзя перезапустить онлайн-игру',
            onPressed: widget.onlinePlayerSide == null ? _startNewGame : null,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    );
  }

  Widget _buildControls(PlayerSide? winner) {
    final hasUndoSnapshot =
        _undoGame != null && !_inputBlocked && !_animationInProgress;
    final canUndo =
        hasUndoSnapshot &&
        (widget.trainingMode ||
            (widget.botDifficulty == BotDifficulty.novice) ||
            (_isExperiencedBotGame &&
                _expertUndoAvailable &&
                winner == null &&
                (widget.expertBotStats?.bonuses ?? 0) > 0));
    final showUndo = _isExperiencedBotGame || canUndo;
    final canPlace =
        !_inputBlocked &&
        _turnActive &&
        !_animationInProgress &&
        _game.pendingReserveCount > 0 &&
        _placementCount > 0 &&
        _game.legalMoves.isEmpty &&
        !_game.mustPlayBonus;
    final canSkipBonus =
        !_inputBlocked &&
        _turnActive &&
        !_animationInProgress &&
        _game.canRollBonus &&
        _game.legalMoves.isEmpty &&
        !_game.mustPlayBonus;

    final panelHeight = (MediaQuery.sizeOf(context).height * 0.3)
        .clamp(176.0, 260.0)
        .toDouble();

    return SizedBox(
      key: const Key('game-controls-panel'),
      height: panelHeight,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 14),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_expertBonusAwardedInMatch)
                Container(
                  key: const Key('expert-bot-bonus-awarded'),
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.accent),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.emoji_events_rounded, color: AppColors.accent),
                      SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Серия из 3 побед! Вы получили +1 бонус.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.accentText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  Semantics(
                    liveRegion: true,
                    label: 'Этап хода: $_turnPhaseLabel',
                    child: _InfoChip(
                      icon: Icons.flag_outlined,
                      label: 'Этап',
                      value: _turnPhaseLabel,
                    ),
                  ),
                  AnimatedBuilder(
                    animation: _diceController,
                    builder: (context, child) => _DiceDisplay(
                      values: _diceValues,
                      rolling: _diceRolling,
                      bonusRoll: _pendingBonusRoll,
                      progress: _diceController.value,
                    ),
                  ),
                  _InfoChip(
                    icon: Icons.inventory_2_outlined,
                    label: 'Резерв',
                    value: '${_game.reserveCount}',
                  ),
                  if (_turnActive && _game.remainingDistances.isNotEmpty)
                    _InfoChip(
                      icon: Icons.directions,
                      label: 'Осталось',
                      value: _game.remainingDistances.join(' · '),
                    ),
                  _InfoChip(
                    icon: Icons.circle,
                    label: 'На поле',
                    value:
                        '${_game.shardCount(PlayerSide.white)} : '
                        '${_game.shardCount(PlayerSide.black)}',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('show-game-history'),
                    onPressed: _showHistory,
                    icon: const Icon(Icons.history),
                    label: const Text('История'),
                  ),
                  if (showUndo)
                    OutlinedButton.icon(
                      key: const Key('undo-last-move'),
                      onPressed: canUndo
                          ? _isExperiencedBotGame
                                ? _undoExpertTurn
                                : _undoLastMove
                          : null,
                      icon: const Icon(Icons.undo),
                      label: Text(
                        _isExperiencedBotGame
                            ? 'Отменить ход '
                                  '(${widget.expertBotStats?.bonuses ?? 0})'
                            : widget.botDifficulty == null
                            ? 'Отменить перемещение'
                            : 'Отменить ход и ответ бота',
                      ),
                    ),
                  if (winner == null && !_turnActive && !_inputBlocked)
                    FilledButton.icon(
                      key: const Key('roll-dice'),
                      onPressed: _diceRolling || _diceSettling
                          ? null
                          : _rollDice,
                      icon: const Icon(Icons.casino),
                      label: Text(
                        _diceRolling
                            ? 'Бросаем...'
                            : _diceSettling
                            ? 'Кубики остановились'
                            : 'Бросить кубики',
                      ),
                    ),
                  if (winner == null &&
                      !_inputBlocked &&
                      !_animationInProgress &&
                      _game.canRollBonus)
                    FilledButton.icon(
                      key: const Key('roll-bonus'),
                      onPressed: _rollBonus,
                      icon: const Icon(Icons.casino),
                      label: const Text('Бонусный бросок'),
                    ),
                  if (canPlace)
                    FilledButton.icon(
                      key: const Key('place-reserve'),
                      onPressed: _beginReservePlacement,
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(
                        _placementMode
                            ? 'Выберите пустую ячейку'
                            : 'Выставить из резерва (${_game.pendingReserveCount})',
                      ),
                    ),
                  if (canSkipBonus)
                    OutlinedButton(
                      key: const Key('skip-bonus'),
                      onPressed: _game.pendingReserveCount == 0
                          ? () {
                              setState(_finishTurn);
                            }
                          : null,
                      child: const Text('Закончить ход'),
                    ),
                  if (_noReserveSpaceNotice != null)
                    Text(
                      _noReserveSpaceNotice!,
                      key: const Key('no-reserve-space-notice'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  if (_turnActive && _hasUnavailableTrainingShards)
                    const Text(
                      'Метка показывает шарды, которыми нельзя ходить',
                      key: Key('training-lock-legend'),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  if (_turnActive && _game.mustPlayBonus)
                    const Text(
                      'Нужно сделать третий ход',
                      style: TextStyle(color: AppColors.accentText),
                    ),
                  if (_isBotTurn && winner == null && !_animationInProgress)
                    Text(
                      _botError ??
                          (_turnActive
                              ? 'Бот выбирает ход...'
                              : 'Бот готовится к ходу...'),
                      key: const Key('bot-status'),
                      style: TextStyle(
                        color: _botError == null
                            ? AppColors.textSecondary
                            : AppColors.error,
                      ),
                    ),
                  if (winner != null)
                    Text(
                      'Партия завершена',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.accentText,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  if (_animationInProgress)
                    Text(
                      _diceRolling
                          ? 'Кубики бросаются...'
                          : _captureFlip != null
                          ? 'Переворот пленённых шардов...'
                          : 'Перемещение...',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  if (_placementMode)
                    Text(
                      'Размещено: ${_selectedPlacements.length}/$_placementCount',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShardFlight {
  const _ShardFlight({required this.shard, required this.path});

  final Shard shard;
  final List<Cell> path;
}

class _CaptureFlip {
  _CaptureFlip({
    required this.cell,
    required Set<int> capturedShardIds,
    required this.oldOwner,
    required this.newOwner,
    required this.finalStackSize,
  }) : capturedShardIds = Set.unmodifiable(capturedShardIds);

  final Cell cell;
  final Set<int> capturedShardIds;
  final PlayerSide oldOwner;
  final PlayerSide newOwner;
  final int finalStackSize;
}

class _PlayerBadge extends StatelessWidget {
  const _PlayerBadge({
    required this.label,
    required this.white,
    required this.compact,
  });

  final String label;
  final bool white;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final shardColor = white ? AppColors.surface : const Color(0xFF30383D);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: shardColor,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.textSecondary),
            ),
          ),
          SizedBox(width: compact ? 5 : 7),
          Text(
            label,
            style: TextStyle(
              fontSize: compact ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: AppColors.accent),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}

class _DiceDisplay extends StatelessWidget {
  const _DiceDisplay({
    required this.values,
    required this.rolling,
    required this.bonusRoll,
    required this.progress,
  });

  final List<int> values;
  final bool rolling;
  final bool bonusRoll;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final dieCount = rolling
        ? (bonusRoll ? values.length + 1 : 2)
        : math.max(2, values.length);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.casino_outlined, size: 16, color: AppColors.accent),
          const SizedBox(width: 6),
          const Text(
            'Кубики:',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(width: 7),
          for (var index = 0; index < dieCount; index++) ...[
            if (index > 0) const SizedBox(width: 5),
            _buildDie(index),
          ],
        ],
      ),
    );
  }

  Widget _buildDie(int index) {
    final isRolling =
        rolling && (bonusRoll ? index == values.length : index < 2);
    final faceValue = isRolling
        ? 1 + ((progress * 36 + index * 2).floor() % 6)
        : index < values.length
        ? values[index]
        : null;
    final phase = progress * math.pi * 6 + index * 0.8;
    final offset = isRolling
        ? Offset(math.sin(phase * 2) * 2.5, math.cos(phase * 1.7) * 2)
        : Offset.zero;
    final angle = isRolling
        ? progress * math.pi * 2 + math.sin(phase) * 0.18
        : 0.0;

    return Transform.translate(
      offset: offset,
      child: Transform.rotate(
        key: Key('die-rotation-$index'),
        angle: angle,
        child: Container(
          key: Key('die-$index'),
          width: 25,
          height: 25,
          decoration: BoxDecoration(
            color: const Color(0xFFF4EFE4),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: const Color(0xFFD4C8B2)),
            boxShadow: isRolling
                ? const [
                    BoxShadow(
                      color: Color(0x664A2D1D),
                      blurRadius: 5,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: CustomPaint(painter: _DicePipsPainter(faceValue)),
        ),
      ),
    );
  }
}

class _DicePipsPainter extends CustomPainter {
  const _DicePipsPainter(this.value);

  final int? value;

  static const _positions = <List<Offset>>[
    [Offset(0.5, 0.5)],
    [Offset(0.28, 0.28), Offset(0.72, 0.72)],
    [Offset(0.28, 0.28), Offset(0.5, 0.5), Offset(0.72, 0.72)],
    [
      Offset(0.28, 0.28),
      Offset(0.72, 0.28),
      Offset(0.28, 0.72),
      Offset(0.72, 0.72),
    ],
    [
      Offset(0.28, 0.28),
      Offset(0.72, 0.28),
      Offset(0.5, 0.5),
      Offset(0.28, 0.72),
      Offset(0.72, 0.72),
    ],
    [
      Offset(0.28, 0.25),
      Offset(0.72, 0.25),
      Offset(0.28, 0.5),
      Offset(0.72, 0.5),
      Offset(0.28, 0.75),
      Offset(0.72, 0.75),
    ],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final positions = value == null
        ? const [Offset(0.5, 0.5)]
        : _positions[value! - 1];
    final radius = size.shortestSide * 0.075;
    final paint = Paint()
      ..color = value == null
          ? const Color(0xFFB7AA96)
          : const Color(0xFF29343D);
    for (final position in positions) {
      canvas.drawCircle(
        Offset(position.dx * size.width, position.dy * size.height),
        radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DicePipsPainter oldDelegate) =>
      oldDelegate.value != value;
}

class _BoardMetrics {
  _BoardMetrics(this.size, {this.whiteAtBottom = false})
    : unit = math.min(size.width / 10.5, size.height / 15.011),
      left =
          (size.width - math.min(size.width, size.height * 10.5 / 15.011)) / 2,
      top =
          (size.height - math.min(size.height, size.width * 15.011 / 10.5)) / 2;

  final Size size;
  final bool whiteAtBottom;
  final double unit;
  final double left;
  final double top;

  double get rowPitch => unit * math.sqrt(3) / 2;
  double get cellHeight => unit * 2 / math.sqrt(3);

  double _rowOffset(int row) {
    if (row == 1 || row == 17) {
      return 1.5;
    }
    return row.isOdd ? -0.5 : 0;
  }

  Offset centerOf(Cell cell) {
    final rowIndex = cell.row - 1;
    final center = Offset(
      left + (_rowOffset(cell.row) + cell.column + 1) * unit,
      top + unit / math.sqrt(3) + rowIndex * rowPitch,
    );
    return whiteAtBottom
        ? Offset(size.width - center.dx, size.height - center.dy)
        : center;
  }

  Path hexagon(Cell cell) {
    final center = centerOf(cell);
    final halfWidth = unit / 2;
    final quarterHeight = cellHeight / 4;
    final halfHeight = cellHeight / 2;
    return Path()
      ..moveTo(center.dx, center.dy - halfHeight)
      ..lineTo(center.dx + halfWidth, center.dy - quarterHeight)
      ..lineTo(center.dx + halfWidth, center.dy + quarterHeight)
      ..lineTo(center.dx, center.dy + halfHeight)
      ..lineTo(center.dx - halfWidth, center.dy + quarterHeight)
      ..lineTo(center.dx - halfWidth, center.dy - quarterHeight)
      ..close();
  }

  Cell? cellAt(Offset point) {
    for (var row = 1; row <= Board.rowCount; row++) {
      for (final cell in Board.cellsInRow(row)) {
        if (hexagon(cell).contains(point)) {
          return cell;
        }
      }
    }
    return null;
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.game,
    required this.onCellTap,
    required this.cellInputEnabled,
    required this.boardStyle,
    required this.shardStyle,
    required this.shardColorScheme,
    required this.stackDisplayStyle,
    required this.trainingMode,
    required this.whiteAtBottom,
    required this.selectedShardId,
    required this.destinations,
    required this.selectedPlacements,
    required this.placementMode,
    required this.flight,
    required this.pendingCapture,
    required this.captureFlip,
    required this.flightProgress,
    required this.captureProgress,
  });

  final GameState game;
  final ValueChanged<Cell> onCellTap;
  final bool cellInputEnabled;
  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool trainingMode;
  final bool whiteAtBottom;
  final int? selectedShardId;
  final Set<Cell> destinations;
  final Set<Cell> selectedPlacements;
  final bool placementMode;
  final _ShardFlight? flight;
  final _CaptureFlip? pendingCapture;
  final _CaptureFlip? captureFlip;
  final double flightProgress;
  final double captureProgress;

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final metrics = _BoardMetrics(size, whiteAtBottom: whiteAtBottom);
    return [
      for (var row = 1; row <= Board.rowCount; row++)
        for (final cell in Board.cellsInRow(row))
          CustomPainterSemantics(
            key: ValueKey(cell),
            rect: metrics.hexagon(cell).getBounds(),
            properties: SemanticsProperties(
              label: _cellLabel(cell),
              textDirection: TextDirection.ltr,
              button: true,
              enabled: cellInputEnabled,
              onTap: cellInputEnabled ? () => onCellTap(cell) : null,
            ),
          ),
    ];
  };

  String _cellLabel(Cell cell) {
    final stack = game.at(cell);
    final labels = [
      'Ряд ${cell.row}, ячейка ${cell.column + 1}',
      if (Board.redCells.contains(cell)) 'красная ячейка',
      if (stack.isEmpty) 'пустая',
      if (stack.isNotEmpty)
        'стопка из ${stack.length}: '
            'белых ${stack.where((shard) => shard.owner == PlayerSide.white).length}, '
            'чёрных ${stack.where((shard) => shard.owner == PlayerSide.black).length}',
      if (destinations.contains(cell)) 'доступная цель',
      if (selectedPlacements.contains(cell)) 'выбрана для резерва',
      if (stack.any((shard) => game.isFrozen(shard.id))) 'замороженная',
    ];
    return labels.join(', ');
  }

  @override
  void paint(Canvas canvas, Size size) {
    paintBoardBackdrop(canvas, size, boardStyle);
    final metrics = _BoardMetrics(size, whiteAtBottom: whiteAtBottom);
    final palette = boardStyle.palette;
    final fill = Paint()..style = PaintingStyle.fill;
    final highlightPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, metrics.unit * 0.055);

    for (var row = 1; row <= Board.rowCount; row++) {
      for (final cell in Board.cellsInRow(row)) {
        final path = metrics.hexagon(cell);
        final isRed = Board.redCells.contains(cell);
        fill.color = palette.cellColorFor(
          row: cell.row,
          column: cell.column,
          isRed: isRed,
        );
        paintRaisedHexCell(
          canvas,
          path,
          fill.color,
          palette.cellBorderColor,
          metrics.unit,
        );

        if (destinations.contains(cell)) {
          highlightPaint.color = palette.highlightColor;
          canvas.drawPath(path, highlightPaint);
          fill.color = palette.highlightFillColor;
          canvas.drawPath(path, fill);
        } else if (placementMode &&
            cell.row == Board.homeRow(game.currentPlayer) &&
            !game.stacks.containsKey(cell)) {
          highlightPaint.color = palette.highlightColor;
          canvas.drawPath(path, highlightPaint);
        }

        if (selectedPlacements.contains(cell)) {
          highlightPaint.color = palette.selectionColor;
          canvas.drawPath(path, highlightPaint);
        }
      }
    }

    for (var row = 1; row <= Board.rowCount; row++) {
      for (final cell in Board.cellsInRow(row)) {
        _paintStack(canvas, metrics, cell);
      }
    }
    if (flight != null) {
      _paintFlight(canvas, metrics, flight!, flightProgress);
    }
    if (captureFlip != null) {
      _paintCaptureFlip(canvas, metrics, captureFlip!, captureProgress);
    }
  }

  void _paintStack(Canvas canvas, _BoardMetrics metrics, Cell cell) {
    final movingShardId = flight?.shard.id;
    final hiddenCaptureIds = {
      ...?pendingCapture?.capturedShardIds,
      ...?captureFlip?.capturedShardIds,
    };
    final stack = game
        .at(cell)
        .where(
          (shard) =>
              shard.id != movingShardId && !hiddenCaptureIds.contains(shard.id),
        )
        .toList(growable: false);
    if (stack.isEmpty) {
      return;
    }

    final center = metrics.centerOf(cell);
    final radius = shardStyle.radiusForCell(metrics.unit);
    final selectedShard = stack
        .where((shard) => shard.id == selectedShardId)
        .firstOrNull;
    final restingStack = selectedShard == null
        ? stack
        : stack.where((shard) => shard.id != selectedShard.id).toList();

    if (restingStack.isNotEmpty) {
      _paintShardStack(canvas, center, radius, restingStack);
    }

    if (selectedShard != null) {
      final lift = radius * (restingStack.isEmpty ? 0.22 : 0.58);
      final selectedCenter = center - Offset(0, lift);
      canvas.drawOval(
        Rect.fromCenter(
          center: center + Offset(0, radius * 0.38),
          width: radius * 1.45,
          height: radius * 0.32,
        ),
        Paint()..color = const Color(0x55000000),
      );
      _paintShard(
        canvas,
        selectedCenter,
        radius,
        selectedShard.owner!,
        boardStyle.palette.selectionColor,
      );
    }
  }

  void _paintShardStack(
    Canvas canvas,
    Offset center,
    double radius,
    List<Shard> stack,
  ) {
    final owner = stack.first.owner!;
    final colors = shardColorScheme.colorsFor(light: owner == PlayerSide.white);
    if (stackDisplayStyle == StackDisplayStyle.count) {
      _paintShard(canvas, center, radius, owner);
    } else {
      final spacing = stackLayerSpacing(radius, stack.length);
      for (var layer = stack.length - 1; layer >= 0; layer--) {
        _paintShard(canvas, center + Offset(0, layer * spacing), radius, owner);
      }
    }
    if (stackDisplayStyle == StackDisplayStyle.count && stack.length > 1) {
      _drawLabel(
        canvas,
        '${stack.length}',
        center,
        math.max(9, radius * 0.72),
        colors.label,
      );
    }

    final frozenCount = stack.where((shard) => game.isFrozen(shard.id)).length;
    final unavailableCount = stack
        .where(
          (shard) =>
              game.isFrozen(shard.id) ||
              (trainingMode && game.hasMovedThisTurn(shard.id)),
        )
        .length;
    if (unavailableCount > 0) {
      final badgeCenter = center + Offset(radius * 0.72, -radius * 0.72);
      final badgeRadius = math.max(4.5, radius * 0.34);
      if (trainingMode) {
        canvas.drawCircle(
          badgeCenter,
          badgeRadius,
          Paint()
            ..color = frozenCount > 0
                ? const Color(0xFF2A6481)
                : const Color(0xFF9A5B28),
        );
        _drawLabel(
          canvas,
          unavailableCount > 9 ? '9+' : '$unavailableCount',
          badgeCenter,
          math.max(5.0, badgeRadius * 0.95),
          Colors.white,
        );
      } else {
        canvas.drawCircle(
          badgeCenter,
          badgeRadius,
          Paint()..color = const Color(0xFF2A6481),
        );
        _drawSnowflake(canvas, badgeCenter, badgeRadius * 0.58);
      }
    }
  }

  void _paintShard(
    Canvas canvas,
    Offset center,
    double radius,
    PlayerSide owner, [
    Color? selectionColor,
  ]) {
    final colors = shardColorScheme.colorsFor(light: owner == PlayerSide.white);
    paintShardToken(
      canvas,
      center: center,
      radius: radius,
      style: shardStyle,
      faceTopColor: colors.faceTop,
      faceBottomColor: colors.faceBottom,
      sideColor: colors.side,
      borderColor: colors.border,
      selectionColor: selectionColor,
    );
  }

  void _paintFlight(
    Canvas canvas,
    _BoardMetrics metrics,
    _ShardFlight flight,
    double progress,
  ) {
    final segmentCount = flight.path.length - 1;
    final scaledProgress = progress.clamp(0.0, 1.0) * segmentCount;
    final segment = math.min(scaledProgress.floor(), segmentCount - 1);
    final segmentProgress = scaledProgress - segment;
    final start = metrics.centerOf(flight.path[segment]);
    final end = metrics.centerOf(flight.path[segment + 1]);
    final position = Offset.lerp(start, end, segmentProgress)!;
    final lift = math.sin(segmentProgress * math.pi) * metrics.unit * 0.13;
    final center = position - Offset(0, lift);
    final radius = shardStyle.radiusForCell(metrics.unit);
    final path = shardShapePath(center, radius * 1.24, shardStyle);
    canvas.drawPath(
      path,
      Paint()
        ..color = boardStyle.palette.selectionColor.withValues(alpha: 136 / 255)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius * 0.22),
    );
    _paintShard(
      canvas,
      center,
      radius,
      flight.shard.owner!,
      boardStyle.palette.selectionColor,
    );
  }

  void _paintCaptureFlip(
    Canvas canvas,
    _BoardMetrics metrics,
    _CaptureFlip flip,
    double progress,
  ) {
    final center = metrics.centerOf(flip.cell);
    final radius = shardStyle.radiusForCell(metrics.unit);
    final rotation = progress.clamp(0.0, 1.0) * math.pi;
    final horizontalScale = math.max(0.035, math.cos(rotation).abs());
    final faceOwner = progress < 0.5 ? flip.oldOwner : flip.newOwner;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(horizontalScale, 1);
    if (horizontalScale < 0.12) {
      canvas.drawPath(
        shardShapePath(Offset.zero, radius, shardStyle),
        Paint()..color = boardStyle.palette.selectionColor,
      );
    } else {
      _paintShard(canvas, Offset.zero, radius, faceOwner);
    }
    if (flip.finalStackSize > 1) {
      _drawLabel(
        canvas,
        '${flip.finalStackSize}',
        Offset.zero,
        math.max(9, radius * 1.1),
        shardColorScheme.colorsFor(light: faceOwner == PlayerSide.white).label,
      );
    }
    canvas.restore();
  }

  void _drawSnowflake(Canvas canvas, Offset center, double radius) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = math.max(0.8, radius * 0.24)
      ..strokeCap = StrokeCap.round;
    for (var spoke = 0; spoke < 3; spoke++) {
      final angle = spoke * math.pi / 3;
      final dx = math.cos(angle) * radius;
      final dy = math.sin(angle) * radius;
      canvas.drawLine(
        Offset(center.dx - dx, center.dy - dy),
        Offset(center.dx + dx, center.dy + dy),
        paint,
      );
    }
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset center,
    double fontSize,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(center.dx - painter.width / 2, center.dy - painter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      oldDelegate.game != game ||
      oldDelegate.onCellTap != onCellTap ||
      oldDelegate.cellInputEnabled != cellInputEnabled ||
      oldDelegate.boardStyle != boardStyle ||
      oldDelegate.shardStyle != shardStyle ||
      oldDelegate.shardColorScheme != shardColorScheme ||
      oldDelegate.stackDisplayStyle != stackDisplayStyle ||
      oldDelegate.trainingMode != trainingMode ||
      oldDelegate.whiteAtBottom != whiteAtBottom ||
      oldDelegate.selectedShardId != selectedShardId ||
      oldDelegate.placementMode != placementMode ||
      oldDelegate.flight != flight ||
      oldDelegate.pendingCapture != pendingCapture ||
      oldDelegate.captureFlip != captureFlip ||
      oldDelegate.flightProgress != flightProgress ||
      oldDelegate.captureProgress != captureProgress ||
      oldDelegate.destinations != destinations ||
      oldDelegate.selectedPlacements != selectedPlacements;
}

class _GameHistoryEntry {
  const _GameHistoryEntry({required this.game, required this.description});

  final GameState game;
  final String description;
}

String _sideLabel(PlayerSide side) =>
    side == PlayerSide.white ? 'белыми' : 'чёрными';

String _sideName(PlayerSide side) =>
    side == PlayerSide.white ? 'Белые' : 'Чёрные';
