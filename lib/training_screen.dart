import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'board_style.dart';
import 'game_screen.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'saved_match.dart';
import 'stack_display_style.dart';

class TrainingScreen extends StatelessWidget {
  const TrainingScreen({
    super.key,
    this.boardStyle = BoardStyle.offlineClassic,
    this.shardStyle = ShardStyle.classicHexagon,
    this.shardColorScheme = ShardColorScheme.classic,
    this.stackDisplayStyle = StackDisplayStyle.count,
    this.soundsEnabled = true,
    this.onMatchChanged,
  });

  final BoardStyle boardStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme shardColorScheme;
  final StackDisplayStyle stackDisplayStyle;
  final bool soundsEnabled;
  final ValueChanged<SavedMatch?>? onMatchChanged;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: AppColors.themeData,
      child: Scaffold(
        appBar: AppBar(title: const Text('Тренировка')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.school_rounded,
                          color: AppColors.accent,
                          size: 36,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'Практика без спешки',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 10),
                        Text(
                          'Партия начинается с обычной расстановки. '
                          'Вы управляете обеими сторонами и можете '
                          'по очереди пробовать ходы за белых и чёрных.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 15,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _TrainingTip(
                    icon: Icons.casino_outlined,
                    text: 'Бросайте кубики и используйте оба значения.',
                  ),
                  const _TrainingTip(
                    icon: Icons.touch_app_outlined,
                    text: 'Нажмите на шард, чтобы увидеть возможные ходы.',
                  ),
                  const _TrainingTip(
                    icon: Icons.flip_camera_android_outlined,
                    text: 'Пробуйте пленение, дубли и выставление из резерва.',
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    key: const Key('start-training'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => GameScreen(
                            trainingMode: true,
                            boardStyle: boardStyle,
                            shardStyle: shardStyle,
                            shardColorScheme: shardColorScheme,
                            stackDisplayStyle: stackDisplayStyle,
                            soundsEnabled: soundsEnabled,
                            onMatchChanged: onMatchChanged,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Начать тренировку'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentSoft,
                      foregroundColor: AppColors.textPrimary,
                      minimumSize: const Size.fromHeight(54),
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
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

class _TrainingTip extends StatelessWidget {
  const _TrainingTip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: AppColors.accent, size: 22),
          const SizedBox(width: 13),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
