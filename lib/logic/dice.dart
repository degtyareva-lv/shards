import 'dart:math';

abstract final class Dice {
  static List<int> rollTwo({Random? random}) {
    final generator = random ?? Random();
    return List.unmodifiable([
      rollOne(random: generator),
      rollOne(random: generator),
    ]);
  }

  static int rollOne({Random? random}) => (random ?? Random()).nextInt(6) + 1;
}
