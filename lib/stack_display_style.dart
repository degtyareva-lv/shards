import 'dart:math' as math;

enum StackDisplayStyle {
  count('Количество цифрой', 'Один шард и число на стопке.'),
  layered('Шарды стопкой', 'Каждый шард нарисован отдельным слоем.');

  const StackDisplayStyle(this.title, this.description);

  final String title;
  final String description;
}

double stackLayerSpacing(double radius, int stackSize) {
  if (stackSize < 2) {
    return 0;
  }
  return math.max(3.0, math.min(4.5, radius * 0.24));
}
