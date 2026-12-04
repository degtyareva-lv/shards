import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shards/main.dart';

void main() {
  testWidgets('opens the home page and starts a game', (tester) async {
    await tester.pumpWidget(const ShardsApp());
    await tester.pumpAndSettle();

    expect(find.text('ШАРДЫ'), findsOneWidget);
    expect(find.byKey(const Key('home-new-game')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-new-game')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('game-board')), findsOneWidget);
    expect(find.text('Ход: Белые'), findsOneWidget);
  });
}
