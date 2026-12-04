import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_theme.dart';
import 'board_style.dart';
import 'logic/board.dart';
import 'shard_colors.dart';
import 'shard_style.dart';
import 'stack_display_style.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.selectedStyle,
    required this.onStyleChanged,
    required this.selectedShardStyle,
    required this.onShardStyleChanged,
    required this.selectedColorScheme,
    required this.onColorSchemeChanged,
    required this.selectedStackDisplayStyle,
    required this.onStackDisplayStyleChanged,
    required this.soundsEnabled,
    required this.onSoundsEnabledChanged,
  });

  final BoardStyle selectedStyle;
  final ValueChanged<BoardStyle> onStyleChanged;
  final ShardStyle selectedShardStyle;
  final ValueChanged<ShardStyle> onShardStyleChanged;
  final ShardColorScheme selectedColorScheme;
  final ValueChanged<ShardColorScheme> onColorSchemeChanged;
  final StackDisplayStyle selectedStackDisplayStyle;
  final ValueChanged<StackDisplayStyle> onStackDisplayStyleChanged;
  final bool soundsEnabled;
  final ValueChanged<bool> onSoundsEnabledChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late BoardStyle _selectedStyle = widget.selectedStyle;
  late ShardStyle _selectedShardStyle = widget.selectedShardStyle;
  late ShardColorScheme _selectedColorScheme = widget.selectedColorScheme;
  late StackDisplayStyle _selectedStackDisplayStyle =
      widget.selectedStackDisplayStyle;
  late bool _soundsEnabled = widget.soundsEnabled;

  void _selectStyle(BoardStyle style) {
    setState(() {
      _selectedStyle = style;
    });
    widget.onStyleChanged(style);
  }

  void _selectShardStyle(ShardStyle style) {
    setState(() {
      _selectedShardStyle = style;
    });
    widget.onShardStyleChanged(style);
  }

  void _selectColorScheme(ShardColorScheme scheme) {
    setState(() {
      _selectedColorScheme = scheme;
    });
    widget.onColorSchemeChanged(scheme);
  }

  void _selectStackDisplayStyle(StackDisplayStyle style) {
    setState(() {
      _selectedStackDisplayStyle = style;
    });
    widget.onStackDisplayStyleChanged(style);
  }

  void _setSoundsEnabled(bool enabled) {
    setState(() {
      _soundsEnabled = enabled;
    });
    widget.onSoundsEnabledChanged(enabled);
  }

  Widget _buildShardStyleOptions(int columns) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
    itemCount: ShardStyle.values.length,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisExtent: 178,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
    ),
    itemBuilder: (context, index) {
      final style = ShardStyle.values[index];
      return _ShardStyleCard(
        key: Key('shard-style-${style.name}'),
        style: style,
        selected: _selectedShardStyle == style,
        onTap: () => _selectShardStyle(style),
      );
    },
  );

  Widget _buildBoardStyleOptions(int columns) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
    itemCount: BoardStyle.values.length,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisExtent: 290,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
    ),
    itemBuilder: (context, index) {
      final style = BoardStyle.values[index];
      return _BoardStyleCard(
        key: Key('board-style-${style.name}'),
        style: style,
        selected: _selectedStyle == style,
        onTap: () => _selectStyle(style),
      );
    },
  );

  Widget _buildColorSchemeOptions(int columns) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
    itemCount: ShardColorScheme.values.length,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisExtent: 178,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
    ),
    itemBuilder: (context, index) {
      final scheme = ShardColorScheme.values[index];
      return _ShardColorSchemeCard(
        key: Key('color-scheme-${scheme.name}'),
        scheme: scheme,
        selected: _selectedColorScheme == scheme,
        onTap: () => _selectColorScheme(scheme),
      );
    },
  );

  Widget _buildStackDisplayOptions(int columns) => GridView.builder(
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
    itemCount: StackDisplayStyle.values.length,
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: columns,
      mainAxisExtent: 178,
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
    ),
    itemBuilder: (context, index) {
      final style = StackDisplayStyle.values[index];
      return _StackDisplayStyleCard(
        key: Key('stack-display-style-${style.name}'),
        style: style,
        selected: _selectedStackDisplayStyle == style,
        shardStyle: widget.selectedShardStyle,
        colorScheme: _selectedColorScheme,
        onTap: () => _selectStackDisplayStyle(style),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
        surfaceTintColor: Colors.transparent,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 700 ? 2 : 1;
          final shardColumns = constraints.maxWidth >= 850
              ? 3
              : constraints.maxWidth >= 600
              ? 2
              : 1;
          final colorColumns = constraints.maxWidth >= 700 ? 2 : 1;
          final stackColumns = constraints.maxWidth >= 700 ? 2 : 1;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: ListView(
                key: const Key('settings-list'),
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  const _SettingsIntro(),
                  const SizedBox(height: 18),
                  Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SwitchListTile(
                      key: const Key('settings-game-sounds-toggle'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 4,
                      ),
                      secondary: Icon(
                        _soundsEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: AppColors.accent,
                      ),
                      title: const Text('Звуки игры'),
                      subtitle: Text(
                        _soundsEnabled
                            ? 'Звуковые эффекты включены'
                            : 'Звуковые эффекты отключены',
                      ),
                      value: _soundsEnabled,
                      onChanged: _setSoundsEnabled,
                    ),
                  ),
                  const SizedBox(height: 14),
                  ExpansionTile(
                    key: const Key('settings-board-style-section'),
                    initiallyExpanded: false,
                    leading: const Icon(Icons.grid_view_rounded),
                    title: const Text('Оформление поля'),
                    subtitle: const Text('Цвета поля и фон'),
                    children: [_buildBoardStyleOptions(columns)],
                  ),
                  const SizedBox(height: 10),
                  ExpansionTile(
                    key: const Key('settings-shard-shape-section'),
                    initiallyExpanded: false,
                    leading: const Icon(Icons.hexagon_outlined),
                    title: const Text('Форма шардов'),
                    subtitle: const Text('Форма и размер фишек'),
                    children: [_buildShardStyleOptions(shardColumns)],
                  ),
                  const SizedBox(height: 10),
                  ExpansionTile(
                    key: const Key('settings-shard-colors-section'),
                    initiallyExpanded: false,
                    leading: const Icon(Icons.color_lens_outlined),
                    title: const Text('Цвет шардов'),
                    subtitle: const Text('Классическая и шоколадная палитры'),
                    children: [_buildColorSchemeOptions(colorColumns)],
                  ),
                  const SizedBox(height: 10),
                  ExpansionTile(
                    key: const Key('settings-stack-display-section'),
                    initiallyExpanded: false,
                    leading: const Icon(Icons.layers_outlined),
                    title: const Text('Отображение стопки'),
                    subtitle: const Text('Число или шарды один на другом'),
                    children: [_buildStackDisplayOptions(stackColumns)],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SettingsIntro extends StatelessWidget {
  const _SettingsIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        children: [
          Icon(Icons.palette_outlined, color: AppColors.accent, size: 30),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Настройки внешнего вида',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                SizedBox(height: 4),
                Text(
                  'Настройте оформление поля и шардов, а также звуки игры.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardStyleCard extends StatelessWidget {
  const _BoardStyleCard({
    super.key,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final BoardStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = style.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.border,
          width: selected ? 2 : 1,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: palette.backdropAccent.withValues(alpha: 35 / 255),
                  blurRadius: 16,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: InkWell(
        key: Key('select-style-${style.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(19),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: CustomPaint(
                    painter: _BoardStylePreviewPainter(style),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            style.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            style.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (selected)
                      Icon(
                        Icons.check_circle_rounded,
                        key: Key('selected-style-${style.name}'),
                        color: AppColors.accent,
                        size: 25,
                      )
                    else
                      Icon(
                        Icons.circle_outlined,
                        color: AppColors.accent.withValues(
                          alpha: 170 / 255,
                        ),
                        size: 24,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoardStylePreviewPainter extends CustomPainter {
  _BoardStylePreviewPainter(this.style);

  final BoardStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    paintBoardBackdrop(canvas, size, style);
    final palette = style.palette;
    final unit = math.min(size.width / 10.5, size.height / 15.011);
    final boardWidth = math.min(size.width, size.height * 10.5 / 15.011);
    final boardHeight = math.min(size.height, size.width * 15.011 / 10.5);
    final left = (size.width - boardWidth) / 2;
    final top = (size.height - boardHeight) / 2;
    final halfWidth = unit / 2;
    final quarterHeight = unit / (2 * math.sqrt(3));
    final halfHeight = unit / math.sqrt(3);
    Offset centerOf(Cell cell) {
      final rowOffset = cell.row == 1 || cell.row == 17
          ? 1.5
          : cell.row.isOdd
          ? -0.5
          : 0.0;
      return Offset(
        left + (rowOffset + cell.column + 1) * unit,
        top + unit / math.sqrt(3) + (cell.row - 1) * unit * math.sqrt(3) / 2,
      );
    }

    for (var row = 1; row <= Board.rowCount; row++) {
      for (final cell in Board.cellsInRow(row)) {
        final center = centerOf(cell);
        final path = Path()
          ..moveTo(center.dx, center.dy - halfHeight)
          ..lineTo(center.dx + halfWidth, center.dy - quarterHeight)
          ..lineTo(center.dx + halfWidth, center.dy + quarterHeight)
          ..lineTo(center.dx, center.dy + halfHeight)
          ..lineTo(center.dx - halfWidth, center.dy + quarterHeight)
          ..lineTo(center.dx - halfWidth, center.dy - quarterHeight)
          ..close();
        final isRed = Board.redCells.contains(cell);
        paintRaisedHexCell(
          canvas,
          path,
          palette.cellColorFor(
            row: cell.row,
            column: cell.column,
            isRed: isRed,
          ),
          palette.cellBorderColor,
          unit,
        );
      }
    }

    for (final shard in [
      (cell: const Cell(2, 3), white: true),
      (cell: const Cell(16, 6), white: false),
    ]) {
      paintShardToken(
        canvas,
        center: centerOf(shard.cell),
        radius: ShardStyle.classicHexagon.radiusForCell(unit),
        style: ShardStyle.classicHexagon,
        faceTopColor: shard.white
            ? const Color(0xFFFFFEF7)
            : const Color(0xFF48545E),
        faceBottomColor: shard.white
            ? const Color(0xFFE9E0D2)
            : const Color(0xFF202A32),
        sideColor: shard.white
            ? const Color(0xFFA38E76)
            : const Color(0xFF10171D),
        borderColor: shard.white
            ? const Color(0xFF8D7964)
            : const Color(0xFF101820),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BoardStylePreviewPainter oldDelegate) =>
      oldDelegate.style != style;
}

class _ShardStyleCard extends StatelessWidget {
  const _ShardStyleCard({
    super.key,
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final ShardStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: Key('select-shard-style-${style.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: CustomPaint(
                    painter: _ShardStylePreviewPainter(style),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 4, 1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            style.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            style.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        key: Key('selected-shard-style'),
                        color: AppColors.accent,
                        size: 22,
                      )
                    else
                      const Icon(
                        Icons.circle_outlined,
                        color: AppColors.textSecondary,
                        size: 21,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShardStylePreviewPainter extends CustomPainter {
  _ShardStylePreviewPainter(this.style);

  final ShardStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.surfaceMuted, AppColors.canvas],
        ).createShader(Offset.zero & size),
    );
    final radius =
        math.min(size.width * 0.12, size.height * 0.28) *
        0.8 *
        style.cellScale /
        ShardStyle.classicHexagon.cellScale;
    for (final sample in [
      (x: 0.25, white: true),
      (x: 0.5, white: false),
      (x: 0.75, white: true),
    ]) {
      final isWhite = sample.white;
      paintShardToken(
        canvas,
        center: Offset(size.width * sample.x, size.height * 0.48),
        radius: radius,
        style: style,
        faceTopColor: isWhite
            ? const Color(0xFFFFFEF7)
            : const Color(0xFF48545E),
        faceBottomColor: isWhite
            ? const Color(0xFFE9E0D2)
            : const Color(0xFF202A32),
        sideColor: isWhite ? const Color(0xFFA38E76) : const Color(0xFF10171D),
        borderColor: isWhite
            ? const Color(0xFF8D7964)
            : const Color(0xFF101820),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShardStylePreviewPainter oldDelegate) =>
      oldDelegate.style != style;
}

class _ShardColorSchemeCard extends StatelessWidget {
  const _ShardColorSchemeCard({
    super.key,
    required this.scheme,
    required this.selected,
    required this.onTap,
  });

  final ShardColorScheme scheme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: Key('select-color-scheme-${scheme.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: CustomPaint(
                    painter: _ShardColorPreviewPainter(scheme),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 4, 1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scheme.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            scheme.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        key: Key('selected-color-scheme'),
                        color: AppColors.accent,
                        size: 22,
                      )
                    else
                      const Icon(
                        Icons.circle_outlined,
                        color: AppColors.textSecondary,
                        size: 21,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShardColorPreviewPainter extends CustomPainter {
  _ShardColorPreviewPainter(this.scheme);

  final ShardColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.surfaceMuted, AppColors.canvas],
        ).createShader(Offset.zero & size),
    );
    final radius = math.min(size.width * 0.12, size.height * 0.28);
    for (final sample in [(x: 0.35, light: true), (x: 0.65, light: false)]) {
      final colors = scheme.colorsFor(light: sample.light);
      paintShardToken(
        canvas,
        center: Offset(size.width * sample.x, size.height * 0.48),
        radius: radius,
        style: ShardStyle.classicHexagon,
        faceTopColor: colors.faceTop,
        faceBottomColor: colors.faceBottom,
        sideColor: colors.side,
        borderColor: colors.border,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ShardColorPreviewPainter oldDelegate) =>
      oldDelegate.scheme != scheme;
}

class _StackDisplayStyleCard extends StatelessWidget {
  const _StackDisplayStyleCard({
    super.key,
    required this.style,
    required this.selected,
    required this.shardStyle,
    required this.colorScheme,
    required this.onTap,
  });

  final StackDisplayStyle style;
  final bool selected;
  final ShardStyle shardStyle;
  final ShardColorScheme colorScheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        key: Key('select-stack-display-style-${style.name}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: CustomPaint(
                    painter: _StackDisplayPreviewPainter(
                      style,
                      shardStyle,
                      colorScheme,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 4, 1),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            style.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            style.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    if (selected)
                      const Icon(
                        Icons.check_circle_rounded,
                        key: Key('selected-stack-display-style'),
                        color: AppColors.accent,
                        size: 22,
                      )
                    else
                      const Icon(
                        Icons.circle_outlined,
                        color: AppColors.textSecondary,
                        size: 21,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StackDisplayPreviewPainter extends CustomPainter {
  _StackDisplayPreviewPainter(this.displayStyle, this.shardStyle, this.scheme);

  final StackDisplayStyle displayStyle;
  final ShardStyle shardStyle;
  final ShardColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.surfaceMuted, AppColors.canvas],
        ).createShader(Offset.zero & size),
    );
    final radius =
        math.min(size.width * 0.12, size.height * 0.28) *
        0.8 *
        shardStyle.cellScale /
        ShardStyle.classicHexagon.cellScale;
    final center = Offset(size.width / 2, size.height * 0.43);
    final colors = scheme.colorsFor(light: true);

    void paintToken(Offset tokenCenter) {
      paintShardToken(
        canvas,
        center: tokenCenter,
        radius: radius,
        style: shardStyle,
        faceTopColor: colors.faceTop,
        faceBottomColor: colors.faceBottom,
        sideColor: colors.side,
        borderColor: colors.border,
      );
    }

    if (displayStyle == StackDisplayStyle.count) {
      paintToken(center);
      final label = TextPainter(
        text: TextSpan(
          text: '5',
          style: TextStyle(
            color: colors.label,
            fontSize: radius * 0.95,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, center - Offset(label.width / 2, label.height / 2));
      return;
    }

    const stackSize = 5;
    final spacing = stackLayerSpacing(radius, stackSize);
    for (var layer = stackSize - 1; layer >= 0; layer--) {
      paintToken(center + Offset(0, layer * spacing));
    }
  }

  @override
  bool shouldRepaint(covariant _StackDisplayPreviewPainter oldDelegate) =>
      oldDelegate.displayStyle != displayStyle ||
      oldDelegate.shardStyle != shardStyle ||
      oldDelegate.scheme != scheme;
}
