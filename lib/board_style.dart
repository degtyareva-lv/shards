import 'dart:math' as math;

import 'package:flutter/material.dart';

enum BoardStyle {
  classic(
    'Янтарная классика',
    'Тёплые медовые ячейки и тёмная гексагональная подложка.',
    BoardPalette._(
      _BackdropPattern.hexagons,
      backdropStart: Color(0xFF0B141D),
      backdropEnd: Color(0xFF1B2A35),
      backdropAccent: Color(0xFFE0A459),
      cellColor: Color(0xFFDA8C4B),
      alternateCellColor: Color(0xFFC97B43),
      shortRowColor: Color(0xFFB9683C),
      redCellColor: Color(0xFFDF3737),
      cellBorderColor: Color(0xFF573F32),
      highlightColor: Color(0xFF8BF0BD),
      highlightFillColor: Color(0x338BF0BD),
      selectionColor: Color(0xFFFFD37A),
    ),
  ),
  jade(
    'Нефритовый сад',
    'Изумрудное поле на фоне переплетённых садовых лиан.',
    BoardPalette._(
      _BackdropPattern.leaves,
      backdropStart: Color(0xFF071B1B),
      backdropEnd: Color(0xFF103C34),
      backdropAccent: Color(0xFF80D3A7),
      cellColor: Color(0xFF61B69A),
      alternateCellColor: Color(0xFF428C76),
      shortRowColor: Color(0xFF286B5A),
      redCellColor: Color(0xFFF07658),
      cellBorderColor: Color(0xFF164A42),
      highlightColor: Color(0xFFE9FF8A),
      highlightFillColor: Color(0x44E9FF8A),
      selectionColor: Color(0xFFFFDF81),
    ),
  ),
  frost(
    'Ледяное сияние',
    'Холодные голубые ячейки и узоры из снежинок.',
    BoardPalette._(
      _BackdropPattern.snowflakes,
      backdropStart: Color(0xFF0B1C32),
      backdropEnd: Color(0xFF1D4260),
      backdropAccent: Color(0xFF9FE8F6),
      cellColor: Color(0xFFC6E8F4),
      alternateCellColor: Color(0xFF9DD2E7),
      shortRowColor: Color(0xFF78B3CA),
      redCellColor: Color(0xFFE55771),
      cellBorderColor: Color(0xFF3D6980),
      highlightColor: Color(0xFF62F3E2),
      highlightFillColor: Color(0x4462F3E2),
      selectionColor: Color(0xFFFFE08A),
    ),
  ),
  cosmos(
    'Космическая пыль',
    'Фиолетовые ячейки среди звёзд и орбит.',
    BoardPalette._(
      _BackdropPattern.stars,
      backdropStart: Color(0xFF100D26),
      backdropEnd: Color(0xFF24204A),
      backdropAccent: Color(0xFFB4A5FF),
      cellColor: Color(0xFF8A78D0),
      alternateCellColor: Color(0xFF6658AC),
      shortRowColor: Color(0xFF4D3D91),
      redCellColor: Color(0xFFFF689A),
      cellBorderColor: Color(0xFF302858),
      highlightColor: Color(0xFF69F5FF),
      highlightFillColor: Color(0x4469F5FF),
      selectionColor: Color(0xFFFFE49A),
    ),
  ),
  parchment(
    'Старинная карта',
    'Песочные ячейки на фоне старинной карты с контурами.',
    BoardPalette._(
      _BackdropPattern.contours,
      backdropStart: Color(0xFF392C21),
      backdropEnd: Color(0xFF685036),
      backdropAccent: Color(0xFFE3C47E),
      cellColor: Color(0xFFE0BE80),
      alternateCellColor: Color(0xFFCFA86C),
      shortRowColor: Color(0xFFAA7D4A),
      redCellColor: Color(0xFFB94C3B),
      cellBorderColor: Color(0xFF755638),
      highlightColor: Color(0xFF477F63),
      highlightFillColor: Color(0x44477F63),
      selectionColor: Color(0xFFF8E2A1),
    ),
  ),
  offlineClassic(
    'Классика офлайн',
    'Зелёное поле с оранжевыми рядами и красными ячейками, как в оригинале.',
    BoardPalette._(
      _BackdropPattern.plain,
      backdropStart: Color(0xFF287A5C),
      backdropEnd: Color(0xFF347057),
      backdropAccent: Color(0xFFA6C9B2),
      cellColor: Color(0xFFF6A25E),
      alternateCellColor: Color(0xFFF6A25E),
      shortRowColor: Color(0xFFF28B54),
      redCellColor: Color(0xFFE5322C),
      cellBorderColor: Color(0xFF98694A),
      highlightColor: Color(0xFFFFF071),
      highlightFillColor: Color(0x66FFF071),
      selectionColor: Color(0xFFFFFFFF),
    ),
  );

  const BoardStyle(this.title, this.description, this.palette);

  final String title;
  final String description;
  final BoardPalette palette;
}

class BoardPalette {
  const BoardPalette._(
    this._pattern, {
    required this.backdropStart,
    required this.backdropEnd,
    required this.backdropAccent,
    required this.cellColor,
    required this.alternateCellColor,
    this.shortRowColor,
    required this.redCellColor,
    required this.cellBorderColor,
    required this.highlightColor,
    required this.highlightFillColor,
    required this.selectionColor,
  });

  final Color backdropStart;
  final Color backdropEnd;
  final Color backdropAccent;
  final Color cellColor;
  final Color alternateCellColor;
  final Color? shortRowColor;
  final Color redCellColor;
  final Color cellBorderColor;
  final Color highlightColor;
  final Color highlightFillColor;
  final Color selectionColor;
  final _BackdropPattern _pattern;

  Color cellColorFor({
    required int row,
    required int column,
    required bool isRed,
  }) {
    if (isRed) {
      return redCellColor;
    }
    if ((row == 1 || row == 17) && shortRowColor != null) {
      return shortRowColor!;
    }
    return (row + column).isOdd ? alternateCellColor : cellColor;
  }
}

enum _BackdropPattern { plain, hexagons, leaves, snowflakes, stars, contours }

void paintBoardBackdrop(Canvas canvas, Size size, BoardStyle style) {
  final palette = style.palette;
  final bounds = Offset.zero & size;
  canvas.drawRect(
    bounds,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [palette.backdropStart, palette.backdropEnd],
      ).createShader(bounds),
  );

  final detail = palette.backdropAccent.withValues(alpha: 42 / 255);
  switch (palette._pattern) {
    case _BackdropPattern.plain:
      return;
    case _BackdropPattern.hexagons:
      _paintHexagons(canvas, size, detail);
    case _BackdropPattern.leaves:
      _paintLeaves(canvas, size, detail);
    case _BackdropPattern.snowflakes:
      _paintSnowflakes(canvas, size, detail);
    case _BackdropPattern.stars:
      _paintStars(canvas, size, detail);
    case _BackdropPattern.contours:
      _paintContours(canvas, size, detail);
  }
}

void paintRaisedHexCell(
  Canvas canvas,
  Path path,
  Color faceColor,
  Color borderColor,
  double unit,
) {
  final bounds = path.getBounds();
  final depth = math.min(1.6, math.max(0.8, unit * 0.045));
  canvas.drawPath(
    path.shift(Offset(0, depth)),
    Paint()..color = Color.lerp(faceColor, Colors.black, 0.28)!,
  );
  canvas.drawPath(
    path,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(faceColor, Colors.white, 0.06)!,
          faceColor,
          Color.lerp(faceColor, Colors.black, 0.08)!,
        ],
        stops: const [0, 0.52, 1],
      ).createShader(bounds),
  );
  canvas.drawPath(
    path,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, unit * 0.018)
      ..color = borderColor,
  );

  final bevelWidth = math.max(0.65, unit * 0.018);
  final upperBevel = Path()
    ..moveTo(bounds.center.dx, bounds.top)
    ..lineTo(bounds.left, bounds.top + bounds.height * 0.25)
    ..moveTo(bounds.center.dx, bounds.top)
    ..lineTo(bounds.right, bounds.top + bounds.height * 0.25);
  canvas.drawPath(
    upperBevel,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bevelWidth
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(
        faceColor,
        Colors.white,
        0.3,
      )!.withValues(alpha: 0.58),
  );

  final lowerBevel = Path()
    ..moveTo(bounds.right, bounds.top + bounds.height * 0.25)
    ..lineTo(bounds.right, bounds.bottom - bounds.height * 0.25)
    ..lineTo(bounds.center.dx, bounds.bottom);
  canvas.drawPath(
    lowerBevel,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bevelWidth
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(
        faceColor,
        Colors.black,
        0.34,
      )!.withValues(alpha: 0.58),
  );
}

void _paintHexagons(Canvas canvas, Size size, Color color) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1;
  const radius = 30.0;
  const pitchX = radius * 1.75;
  const pitchY = radius * 1.5;
  for (var row = -1; row < size.height / pitchY + 1; row++) {
    for (var column = -1; column < size.width / pitchX + 1; column++) {
      final center = Offset(
        column * pitchX + (row.isEven ? 0 : pitchX / 2),
        row * pitchY,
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

void _paintLeaves(Canvas canvas, Size size, Color color) {
  final branchPaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final leafPaint = Paint()
    ..color = color
    ..style = PaintingStyle.fill;
  for (final side in [0.0, size.width]) {
    final direction = side == 0 ? 1.0 : -1.0;
    for (var branch = 0; branch < 4; branch++) {
      final y = (branch + 0.5) * size.height / 4;
      final path = Path()
        ..moveTo(side, y + 34)
        ..cubicTo(
          side + direction * 38,
          y + 8,
          side + direction * 10,
          y - 22,
          side + direction * 44,
          y - 46,
        );
      canvas.drawPath(path, branchPaint);
      for (var leaf = 0; leaf < 3; leaf++) {
        final point = Offset(
          side + direction * (12 + leaf * 11),
          y + 20 - leaf * 24,
        );
        canvas.drawOval(
          Rect.fromCenter(center: point, width: 18, height: 8),
          leafPaint,
        );
      }
    }
  }
}

void _paintSnowflakes(Canvas canvas, Size size, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 1.2
    ..strokeCap = StrokeCap.round;
  const spacingX = 82.0;
  const spacingY = 76.0;
  for (var row = 0; row * spacingY < size.height; row++) {
    for (var column = 0; column * spacingX < size.width; column++) {
      final center = Offset(
        column * spacingX + (row.isEven ? 16 : 54),
        row * spacingY + 18,
      );
      final radius = 5.0 + ((row + column) % 3) * 2;
      for (var spoke = 0; spoke < 3; spoke++) {
        final angle = spoke * math.pi / 3;
        final delta = Offset(
          math.cos(angle) * radius,
          math.sin(angle) * radius,
        );
        canvas.drawLine(center - delta, center + delta, paint);
      }
    }
  }
}

void _paintStars(Canvas canvas, Size size, Color color) {
  final paint = Paint()..color = color;
  final safeWidth = math.max(size.width, 1.0);
  final safeHeight = math.max(size.height, 1.0);
  for (var star = 0; star < 52; star++) {
    final x = (star * 73.7 + 19) % safeWidth;
    final y = (star * 127.3 + 31) % safeHeight;
    final radius = 0.8 + (star % 4) * 0.55;
    canvas.drawCircle(Offset(x, y), radius, paint);
  }

  final orbitPaint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(size.width * 0.18, size.height * 0.74),
      width: size.width * 0.44,
      height: size.height * 0.19,
    ),
    orbitPaint,
  );
  canvas.drawOval(
    Rect.fromCenter(
      center: Offset(size.width * 0.82, size.height * 0.22),
      width: size.width * 0.34,
      height: size.height * 0.15,
    ),
    orbitPaint,
  );
}

void _paintContours(Canvas canvas, Size size, Color color) {
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  for (var line = 0; line < 6; line++) {
    final baseY = (line + 0.5) * size.height / 6;
    final path = Path()..moveTo(0, baseY);
    for (var step = 1; step <= 12; step++) {
      final x = size.width * step / 12;
      final y = baseY + math.sin(step * 0.72 + line) * 9;
      path.lineTo(x, y);
    }
    canvas.drawPath(path, paint);
  }
  for (var mark = 0; mark < 18; mark++) {
    final x = (mark * 59.0 + 13) % math.max(size.width, 1.0);
    final y = (mark * 83.0 + 7) % math.max(size.height, 1.0);
    canvas.drawCircle(Offset(x, y), 1.2, Paint()..color = color);
  }
}
