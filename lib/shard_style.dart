import 'dart:math' as math;

import 'package:flutter/material.dart';

enum ShardStyle {
  classicHexagon(
    'Классический шестиугольник',
    'Размер — 72% ячейки; чёткие грани и рельеф.',
    0.72,
  ),
  roundedHexagon(
    'Шестиугольник с закруглёнными углами',
    'Размер — 72% ячейки; мягкие грани и лёгкий рельеф.',
    0.72,
  ),
  roundedHexagon60(
    'Скруглённый шестиугольник · 60%',
    'Размер шарда — 60% ячейки.',
    0.6,
  ),
  circle('Круг', 'Диаметр — 56% размера ячейки.', 0.56);

  const ShardStyle(this.title, this.description, this.cellScale);

  final String title;
  final String description;
  final double cellScale;

  double radiusForCell(double cellWidth) => cellWidth * cellScale / 2;
}

Path shardShapePath(Offset center, double radius, ShardStyle style) {
  if (style == ShardStyle.circle) {
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  final halfHeight = radius * 2 / math.sqrt(3);
  final points = [
    center + Offset(0, -halfHeight),
    center + Offset(radius, -halfHeight / 2),
    center + Offset(radius, halfHeight / 2),
    center + Offset(0, halfHeight),
    center + Offset(-radius, halfHeight / 2),
    center + Offset(-radius, -halfHeight / 2),
  ];

  if (style == ShardStyle.classicHexagon) {
    return Path()..addPolygon(points, true);
  }

  const cornerRadiusFactor = 0.18;
  final firstIncoming =
      points[0] + (points[5] - points[0]) * cornerRadiusFactor;
  final path = Path()..moveTo(firstIncoming.dx, firstIncoming.dy);
  for (var index = 0; index < points.length; index++) {
    final vertex = points[index];
    final next = points[(index + 1) % points.length];
    final outgoing = vertex + (next - vertex) * cornerRadiusFactor;
    final incoming = next + (vertex - next) * cornerRadiusFactor;
    path
      ..quadraticBezierTo(vertex.dx, vertex.dy, outgoing.dx, outgoing.dy)
      ..lineTo(incoming.dx, incoming.dy);
  }
  return path..close();
}

void paintShardToken(
  Canvas canvas, {
  required Offset center,
  required double radius,
  required ShardStyle style,
  required Color faceTopColor,
  required Color faceBottomColor,
  required Color sideColor,
  required Color borderColor,
  Color? selectionColor,
}) {
  final depth = math.min(radius * 0.14, 3.0);
  final face = shardShapePath(center, radius, style);

  if (selectionColor != null) {
    canvas.drawPath(
      shardShapePath(center, radius + radius * 0.09, style),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, radius * 0.13)
        ..color = selectionColor.withValues(alpha: 0.78),
    );
  }

  canvas.drawPath(
    face.shift(Offset(0, depth * 1.5)),
    Paint()..color = const Color(0x44000000),
  );
  canvas.drawPath(
    shardShapePath(center + Offset(0, depth), radius, style),
    Paint()..color = sideColor,
  );
  canvas.drawPath(
    shardShapePath(center + Offset(0, depth), radius, style),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, radius * 0.055)
      ..color = borderColor,
  );
  canvas.drawPath(
    face,
    Paint()
      ..shader =
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [faceTopColor, faceBottomColor],
          ).createShader(
            Rect.fromCenter(
              center: center,
              width: radius * 2,
              height: radius * 4 / math.sqrt(3),
            ),
          ),
  );
  canvas.drawPath(
    face,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, radius * 0.05)
      ..color = borderColor,
  );

  canvas.save();
  canvas
    ..translate(center.dx, center.dy)
    ..scale(0.88);
  canvas.drawPath(
    shardShapePath(Offset.zero, radius, style),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.7, radius * 0.035)
      ..color = Colors.white.withValues(alpha: 0.18),
  );
  canvas.restore();
}
