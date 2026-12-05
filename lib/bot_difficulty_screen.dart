import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'board_style.dart';
import 'expert_bot_stats.dart';
import 'game_screen.dart';
import 'logic/bot.dart';
import 'logic/board.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'saved_match.dart';
import 'stack_display_style.dart';

class BotDifficultyScreen extends StatelessWidget {
  const BotDifficultyScreen({
    super.key,
    required this.boardStyle,
    required this.shardStyle,
    required this.shardColorScheme,
    required this.stackDisplayStyle,
    required this.soundsEnabled,
    this.random,
    this.onMatchChanged,
    this.expertBotStats,
  });

  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool soundsEnabled;
  final math.Random? random;
  final ValueChanged<SavedMatch?>? onMatchChanged;
  final ExpertBotStats? expertBotStats;

  void _startGame(BuildContext context, BotDifficulty difficulty) {
    final playerSide = (random ?? math.Random()).nextBool()
        ? PlayerSide.white
        : PlayerSide.black;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _BotMatchReadyScreen(
          difficulty: difficulty,
          playerSide: playerSide,
          boardStyle: boardStyle,
          shardStyle: shardStyle,
          shardColorScheme: shardColorScheme,
          stackDisplayStyle: stackDisplayStyle,
          soundsEnabled: soundsEnabled,
          onMatchChanged: onMatchChanged,
          expertBotStats: expertBotStats,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        appBar: AppBar(title: const Text('Игра против бота')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Выберите сложность',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Сначала выберите уровень сложности, затем жребий определит ваш цвет.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 22),
                  for (final difficulty in BotDifficulty.values) ...[
                    _DifficultyCard(
                      difficulty: difficulty,
                      expertBotStats: expertBotStats,
                      onTap: () => _startGame(context, difficulty),
                    ),
                    if (difficulty != BotDifficulty.values.last)
                      const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BotMatchReadyScreen extends StatefulWidget {
  const _BotMatchReadyScreen({
    required this.difficulty,
    required this.playerSide,
    required this.boardStyle,
    required this.shardStyle,
    required this.shardColorScheme,
    required this.stackDisplayStyle,
    required this.soundsEnabled,
    required this.onMatchChanged,
    required this.expertBotStats,
  });

  static const displayDuration = Duration(seconds: 3);

  final BotDifficulty difficulty;
  final PlayerSide playerSide;
  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool soundsEnabled;
  final ValueChanged<SavedMatch?>? onMatchChanged;
  final ExpertBotStats? expertBotStats;

  @override
  State<_BotMatchReadyScreen> createState() => _BotMatchReadyScreenState();
}

class _BotMatchReadyScreenState extends State<_BotMatchReadyScreen> {
  Timer? _startTimer;
  Animation<double>? _routeAnimation;
  AnimationStatusListener? _routeAnimationListener;
  bool _displayTimerStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_displayTimerStarted || _routeAnimationListener != null) {
      return;
    }

    final animation = ModalRoute.of(context)?.animation;
    if (animation == null || animation.status == AnimationStatus.completed) {
      _startDisplayTimer();
      return;
    }

    _routeAnimation = animation;
    _routeAnimationListener = (status) {
      if (status == AnimationStatus.completed) {
        _removeRouteAnimationListener();
        _startDisplayTimer();
      }
    };
    animation.addStatusListener(_routeAnimationListener!);
  }

  void _startDisplayTimer() {
    if (_displayTimerStarted) {
      return;
    }
    _displayTimerStarted = true;
    _startTimer = Timer(_BotMatchReadyScreen.displayDuration, _startGame);
  }

  void _removeRouteAnimationListener() {
    final animation = _routeAnimation;
    final listener = _routeAnimationListener;
    if (animation != null && listener != null) {
      animation.removeStatusListener(listener);
    }
    _routeAnimation = null;
    _routeAnimationListener = null;
  }

  void _startGame() {
    if (!mounted) {
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => GameScreen(
          boardStyle: widget.boardStyle,
          shardStyle: widget.shardStyle,
          shardColorScheme: widget.shardColorScheme,
          stackDisplayStyle: widget.stackDisplayStyle,
          soundsEnabled: widget.soundsEnabled,
          botDifficulty: widget.difficulty,
          botSide: widget.playerSide.opponent,
          onMatchChanged: widget.onMatchChanged,
          expertBotStats: widget.expertBotStats,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _removeRouteAnimationListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final botSide = widget.playerSide.opponent;
    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        appBar: AppBar(title: const Text('Жребий')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.casino_rounded,
                    color: AppColors.accent,
                    size: 52,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Жребий определил цвет',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Вы играете ${_sideLabel(widget.playerSide)}',
                    key: const Key('bot-lot-result'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.accentText,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Бот играет ${_sideLabel(botSide)} · '
                    '${widget.difficulty.label}',
                    key: const Key('bot-lot-opponent'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Партия начнётся автоматически через 3 секунды',
                    key: Key('bot-lot-countdown'),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _sideLabel(PlayerSide side) =>
    side == PlayerSide.white ? 'белыми' : 'чёрными';

class _DifficultyCard extends StatelessWidget {
  const _DifficultyCard({
    required this.difficulty,
    required this.expertBotStats,
    required this.onTap,
  });

  final BotDifficulty difficulty;
  final ExpertBotStats? expertBotStats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final experienced = difficulty == BotDifficulty.experienced;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('bot-difficulty-${difficulty.name}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(
                experienced ? Icons.psychology_alt_rounded : Icons.casino,
                color: AppColors.accent,
                size: 32,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      difficulty.label,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      difficulty.description,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (experienced && expertBotStats != null) ...[
                      const SizedBox(height: 10),
                      AnimatedBuilder(
                        animation: expertBotStats!,
                        builder: (context, _) => Text(
                          'Победы ${expertBotStats!.wins} · '
                          'Поражения ${expertBotStats!.losses} · '
                          'Серия ${expertBotStats!.winStreak} / 3 · '
                          'Бонусы ${expertBotStats!.bonuses}',
                          key: const Key('experienced-bot-stats'),
                          style: const TextStyle(
                            color: AppColors.accentText,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const Icon(Icons.chevron_right, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
