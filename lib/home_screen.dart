import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'board_style.dart';
import 'bot_difficulty_screen.dart';
import 'expert_bot_stats.dart';
import 'game_screen.dart';
import 'rules_screen.dart';
import 'settings_screen.dart';
import 'online/online_hub_screen.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'saved_match.dart';
import 'stack_display_style.dart';
import 'training_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.boardStyle = BoardStyle.offlineClassic,
    this.onBoardStyleChanged,
    this.shardStyle = ShardStyle.classicHexagon,
    this.onShardStyleChanged,
    this.shardColorScheme = ShardColorScheme.classic,
    this.onShardColorSchemeChanged,
    this.stackDisplayStyle = StackDisplayStyle.count,
    this.onStackDisplayStyleChanged,
    this.soundsEnabled = true,
    this.onSoundsEnabledChanged,
    this.expertBotStats,
    this.savedMatch,
    this.onResumeMatch,
    this.onMatchChanged,
    this.storageError,
  });

  final BoardStyle boardStyle;
  final ValueChanged<BoardStyle>? onBoardStyleChanged;
  final ShardStyle shardStyle;
  final ValueChanged<ShardStyle>? onShardStyleChanged;
  final ShardColorScheme shardColorScheme;
  final ValueChanged<ShardColorScheme>? onShardColorSchemeChanged;
  final StackDisplayStyle stackDisplayStyle;
  final ValueChanged<StackDisplayStyle>? onStackDisplayStyleChanged;
  final bool soundsEnabled;
  final ValueChanged<bool>? onSoundsEnabledChanged;
  final ExpertBotStats? expertBotStats;
  final SavedMatch? savedMatch;
  final VoidCallback? onResumeMatch;
  final ValueChanged<SavedMatch?>? onMatchChanged;
  final String? storageError;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: Stack(
          fit: StackFit.expand,
          children: [
            const CustomPaint(painter: _HexBackdropPainter()),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xCCE9DDC8),
                    Color(0x99E9DDC8),
                    Color(0xEEE9DDC8),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 12,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const _HeroBoard(),
                              const SizedBox(height: 12),
                              const Text(
                                'ШАРДЫ',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 38,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 7,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Захватывай. Перемещайся. Побеждай.',
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(
                                      color: AppColors.textSecondary,
                                      fontWeight: FontWeight.w400,
                                    ),
                              ),
                              if (expertBotStats != null) ...[
                                const SizedBox(height: 16),
                                AnimatedBuilder(
                                  animation: expertBotStats!,
                                  builder: (context, child) => Container(
                                    key: const Key('home-expert-bot-stats'),
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.psychology_alt_rounded,
                                          color: AppColors.accent,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            'Опытный бот · '
                                            'Победы ${expertBotStats!.wins} · '
                                            'Поражения ${expertBotStats!.losses}\n'
                                            'Серия ${expertBotStats!.winStreak} / 3',
                                            style: const TextStyle(
                                              color: AppColors.textSecondary,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          children: [
                                            const Icon(
                                              Icons.stars_rounded,
                                              color: AppColors.accent,
                                            ),
                                            Text(
                                              '${expertBotStats!.bonuses}',
                                              key: const Key(
                                                'home-expert-bot-bonuses',
                                              ),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (storageError case final error?) ...[
                                const SizedBox(height: 16),
                                Container(
                                  key: const Key('storage-error-banner'),
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.error),
                                  ),
                                  child: Text(
                                    error,
                                    style: const TextStyle(
                                      color: AppColors.error,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              ],
                              if (savedMatch != null &&
                                  onResumeMatch != null) ...[
                                const SizedBox(height: 18),
                                Container(
                                  key: const Key('saved-match-prompt'),
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: AppColors.accent),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Есть незавершённая партия',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          key: const Key('home-resume-game'),
                                          onPressed: onResumeMatch,
                                          icon: const Icon(
                                            Icons.play_arrow_rounded,
                                          ),
                                          label: const Text('Продолжить'),
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                AppColors.accentSoft,
                                            foregroundColor:
                                                AppColors.accentText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              _MenuButton(
                                key: const Key('home-new-game'),
                                label: 'Новая игра',
                                subtitle: 'Начать партию с чистого поля',
                                icon: Icons.play_arrow_rounded,
                                primary: true,
                                onPressed: () => _open(
                                  context,
                                  GameScreen(
                                    boardStyle: boardStyle,
                                    shardStyle: shardStyle,
                                    shardColorScheme: shardColorScheme,
                                    stackDisplayStyle: stackDisplayStyle,
                                    soundsEnabled: soundsEnabled,
                                    expertBotStats: expertBotStats,
                                    onMatchChanged: onMatchChanged,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _MenuButton(
                                key: const Key('home-bot'),
                                label: 'Против бота',
                                subtitle: 'Выбрать сложность игры',
                                icon: Icons.smart_toy_outlined,
                                onPressed: () => _open(
                                  context,
                                  BotDifficultyScreen(
                                    boardStyle: boardStyle,
                                    shardStyle: shardStyle,
                                    shardColorScheme: shardColorScheme,
                                    stackDisplayStyle: stackDisplayStyle,
                                    soundsEnabled: soundsEnabled,
                                    expertBotStats: expertBotStats,
                                    onMatchChanged: onMatchChanged,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _MenuButton(
                                key: const Key('home-online'),
                                label: 'Игра по сети',
                                subtitle: 'Соперники, комнаты и рейтинг Elo',
                                icon: Icons.public,
                                onPressed: () =>
                                    _open(context, const OnlineHubScreen()),
                              ),
                              const SizedBox(height: 12),
                              _MenuButton(
                                key: const Key('home-rules'),
                                label: 'Правила',
                                subtitle: 'Цель, ходы и особые случаи',
                                icon: Icons.menu_book_rounded,
                                onPressed: () =>
                                    _open(context, const RulesScreen()),
                              ),
                              const SizedBox(height: 12),
                              _MenuButton(
                                key: const Key('home-training'),
                                label: 'Тренировка',
                                subtitle: 'Освоить ходы в свободном режиме',
                                icon: Icons.school_rounded,
                                onPressed: () => _open(
                                  context,
                                  TrainingScreen(
                                    boardStyle: boardStyle,
                                    shardStyle: shardStyle,
                                    shardColorScheme: shardColorScheme,
                                    stackDisplayStyle: stackDisplayStyle,
                                    soundsEnabled: soundsEnabled,
                                    onMatchChanged: onMatchChanged,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _MenuButton(
                                key: const Key('home-settings'),
                                label: 'Настройки',
                                subtitle: 'Настроить поле, шарды и звуки игры',
                                icon: Icons.palette_outlined,
                                onPressed: () => _open(
                                  context,
                                  SettingsScreen(
                                    selectedStyle: boardStyle,
                                    onStyleChanged:
                                        onBoardStyleChanged ?? (_) {},
                                    selectedShardStyle: shardStyle,
                                    onShardStyleChanged:
                                        onShardStyleChanged ?? (_) {},
                                    selectedColorScheme: shardColorScheme,
                                    onColorSchemeChanged:
                                        onShardColorSchemeChanged ?? (_) {},
                                    selectedStackDisplayStyle:
                                        stackDisplayStyle,
                                    onStackDisplayStyleChanged:
                                        onStackDisplayStyleChanged ?? (_) {},
                                    soundsEnabled: soundsEnabled,
                                    onSoundsEnabledChanged:
                                        onSoundsEnabledChanged ?? (_) {},
                                  ),
                                ),
                              ),
                              const SizedBox(height: 26),
                              const Text(
                                '2 игрока  ·  17 рядов  ·  30 шардов',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({
    super.key,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final foreground = primary ? AppColors.accentText : AppColors.textPrimary;
    return SizedBox(
      width: double.infinity,
      height: 72,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: primary ? AppColors.accentSoft : AppColors.surface,
          foregroundColor: foreground,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(
              color: primary ? AppColors.accent : AppColors.border,
            ),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 25),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: primary
                          ? AppColors.accentText
                          : AppColors.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 15,
              color: primary ? AppColors.accentText : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroBoard extends StatelessWidget {
  const _HeroBoard();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 230,
      height: 154,
      child: CustomPaint(painter: _HeroBoardPainter()),
    );
  }
}

class _HeroBoardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const columns = 5;
    const rows = 3;
    final radius = math.min(size.width / 12, size.height / 5.3);
    final width = math.sqrt(3) * radius;
    final rowPitch = radius * 1.5;
    final cells = <({int row, int column, Offset center})>[];

    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final center = Offset(
          (column + 0.5 * (row % 2) + 0.5) * width,
          radius + row * rowPitch,
        );
        cells.add((row: row, column: column, center: center));
      }
    }

    canvas.save();
    final fill = Paint()..color = const Color(0xFFC9AE88);
    final outline = Paint()
      ..color = const Color(0xFF987A57)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final cell in cells) {
      final path = Path();
      for (var corner = 0; corner < 6; corner++) {
        final angle = math.pi / 3 * corner - math.pi / 6;
        final point = Offset(
          cell.center.dx + radius * math.cos(angle),
          cell.center.dy + radius * math.sin(angle),
        );
        if (corner == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, outline);
    }

    for (final shard in [
      (row: 0, column: 1, white: true),
      (row: 1, column: 2, white: false),
      (row: 2, column: 3, white: true),
    ]) {
      final cell = cells.firstWhere(
        (candidate) =>
            candidate.row == shard.row && candidate.column == shard.column,
      );
      canvas.drawCircle(
        cell.center,
        radius * 0.31,
        Paint()
          ..color = shard.white
              ? const Color(0xFFFFFEFB)
              : const Color(0xFF17232B),
      );
      canvas.drawCircle(
        cell.center,
        radius * 0.31,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0xFF72583D),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HeroBoardPainter oldDelegate) => false;
}

class _HexBackdropPainter extends CustomPainter {
  const _HexBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const stepX = 94.0;
    const stepY = 82.0;
    final radius = 31.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x26725438);

    for (var row = -1; row < size.height / stepY + 1; row++) {
      for (var column = -1; column < size.width / stepX + 1; column++) {
        final center = Offset(
          column * stepX + (row.isEven ? 0 : stepX / 2),
          row * stepY,
        );
        final path = Path();
        for (var corner = 0; corner < 6; corner++) {
          final angle = math.pi / 3 * corner;
          final point = Offset(
            center.dx + radius * math.cos(angle),
            center.dy + radius * math.sin(angle),
          );
          if (corner == 0) {
            path.moveTo(point.dx, point.dy);
          } else {
            path.lineTo(point.dx, point.dy);
          }
        }
        path.close();
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HexBackdropPainter oldDelegate) => false;
}
