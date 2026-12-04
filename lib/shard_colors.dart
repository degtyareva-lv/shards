import 'package:flutter/material.dart';

enum ShardColorScheme {
  classic(
    'Классика',
    'Белые и чёрные шарды.',
    ShardTokenColors(
      faceTop: Color(0xFFFFFEF7),
      faceBottom: Color(0xFFE9E0D2),
      side: Color(0xFFA38E76),
      border: Color(0xFF8D7964),
      label: Color(0xFF202A32),
    ),
    ShardTokenColors(
      faceTop: Color(0xFF48545E),
      faceBottom: Color(0xFF202A32),
      side: Color(0xFF10171D),
      border: Color(0xFF101820),
      label: Colors.white,
    ),
  ),
  chocolateCream(
    'Тёмный шоколад и кремовый бежевый',
    'Шоколадные и кремово-бежевые шарды.',
    ShardTokenColors(
      faceTop: Color(0xFFFFE8C4),
      faceBottom: Color(0xFFE2C99F),
      side: Color(0xFFB79A6C),
      border: Color(0xFF8A6D43),
      label: Color(0xFF3B2A17),
    ),
    ShardTokenColors(
      faceTop: Color(0xFF61402B),
      faceBottom: Color(0xFF3A2418),
      side: Color(0xFF25150D),
      border: Color(0xFF1B100A),
      label: Color(0xFFFFEBD0),
    ),
  );

  const ShardColorScheme(
    this.title,
    this.description,
    this.lightShard,
    this.darkShard,
  );

  final String title;
  final String description;
  final ShardTokenColors lightShard;
  final ShardTokenColors darkShard;

  ShardTokenColors colorsFor({required bool light}) =>
      light ? lightShard : darkShard;
}

class ShardTokenColors {
  const ShardTokenColors({
    required this.faceTop,
    required this.faceBottom,
    required this.side,
    required this.border,
    required this.label,
  });

  final Color faceTop;
  final Color faceBottom;
  final Color side;
  final Color border;
  final Color label;
}
