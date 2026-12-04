import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shards/logic/board.dart';
import 'package:shards/logic/bot.dart';
import 'package:shards/logic/game.dart';

Shard white(int id) => Shard(id: id, owner: PlayerSide.white);
Shard black(int id) => Shard(id: id, owner: PlayerSide.black);

GameState position(Map<Cell, List<Shard>> stacks) => GameState.fromPosition(
  stacks: stacks,
  reserve: [for (var id = 100; id < 110; id++) Shard(id: id, owner: null)],
);

void main() {
  group('bot turn planning', () {
    test('novice plans only moves accepted by the game engine', () {
      final turn = GameState.newGame().beginTurn(dieOne: 2, dieTwo: 5);
      final plan = BotPlanner.planTurn(
        turnState: turn,
        dice: const [2, 5],
        difficulty: BotDifficulty.novice,
        random: Random(17),
      );

      var state = turn;
      for (final move in plan.moves) {
        if (state.canRollBonus && state.mustPlayBonus) {
          state = state.rollBonus(plan.bonusDie!);
        }
        expect(
          state.legalMoves.any(
            (legal) =>
                legal.shardId == move.shardId &&
                legal.direction == move.direction &&
                legal.distance == move.distance,
          ),
          isTrue,
        );
        state = state.move(
          shardId: move.shardId,
          direction: move.direction,
          distance: move.distance,
        );
      }

      expect(state.winner, isNull);
      expect(state.mustPlayBonus, isFalse);
      expect(
        state
            .completeTurn(reservePlacements: plan.reservePlacements)
            .currentPlayer,
        PlayerSide.black,
      );
    });

    test('experienced bot finds a winning move to complete its goal row', () {
      const source = Cell(16, 1);
      final turn = position({
        for (var column = 1; column < 7; column++)
          Cell(17, column): [white(column)],
        source: [white(7)],
        const Cell(16, 9): [black(8)],
      }).beginTurn(dieOne: 1, dieTwo: 2);

      final plan = BotPlanner.planTurn(
        turnState: turn,
        dice: const [1, 2],
        difficulty: BotDifficulty.experienced,
        random: Random(23),
      );

      expect(plan.moves, isNotEmpty);
      var state = turn;
      for (final move in plan.moves) {
        final legalMove = state.legalMoves.firstWhere(
          (legal) =>
              legal.shardId == move.shardId &&
              legal.direction == move.direction &&
              legal.distance == move.distance,
        );
        state = state.move(
          shardId: legalMove.shardId,
          direction: legalMove.direction,
          distance: legalMove.distance,
        );
        if (state.winner != null) {
          break;
        }
      }

      expect(plan.moves.first.destination, const Cell(17, 0));
      expect(state.winner, PlayerSide.white);
    });

    test('experienced evaluation favors occupying a red cell', () {
      final onRed = position({
        const Cell(8, 9): [white(1)],
        const Cell(8, 4): [black(2)],
      });
      final offRed = position({
        const Cell(8, 8): [white(1)],
        const Cell(8, 4): [black(2)],
      });

      expect(
        BotPlanner.evaluatePosition(onRed, PlayerSide.white),
        greaterThan(BotPlanner.evaluatePosition(offRed, PlayerSide.white)),
      );
    });

    test('experienced plan captures a large stack on a red cell and places reserve', () {
      const redCell = Cell(8, 9);
      var state = position({
        const Cell(8, 8): [white(1)],
        const Cell(6, 4): [white(2)],
        redCell: [black(3), black(4), black(5)],
        const Cell(10, 4): [black(6)],
      }).beginTurn(dieOne: 1, dieTwo: 2);

      final plan = BotPlanner.planTurn(
        turnState: state,
        dice: const [1, 2],
        difficulty: BotDifficulty.experienced,
        random: Random(31),
      );

      expect(plan.moves.any((move) => move.destination == redCell), isTrue);
      expect(plan.reservePlacements, hasLength(1));
      for (final move in plan.moves) {
        state = state.move(
          shardId: move.shardId,
          direction: move.direction,
          distance: move.distance,
        );
      }

      expect(
        state
            .completeTurn(reservePlacements: plan.reservePlacements)
            .reserveCount,
        9,
      );
    });

    test('experienced plan follows legal doubles and bonus moves', () {
      final turn = GameState.newGame().beginTurn(dieOne: 2, dieTwo: 2);
      final plan = BotPlanner.planTurn(
        turnState: turn,
        dice: const [2, 2],
        difficulty: BotDifficulty.experienced,
        random: Random(41),
      );

      var state = turn;
      var bonusRolled = false;
      for (var index = 0; index < plan.moves.length; index++) {
        if (index == 2 && plan.bonusDie != null && !bonusRolled) {
          state = state.rollBonus(plan.bonusDie!);
          bonusRolled = true;
        }
        final move = plan.moves[index];
        expect(
          state.legalMoves.any(
            (legal) =>
                legal.shardId == move.shardId &&
                legal.direction == move.direction &&
                legal.distance == move.distance,
          ),
          isTrue,
        );
        state = state.move(
          shardId: move.shardId,
          direction: move.direction,
          distance: move.distance,
        );
        if (index == 1 && plan.bonusDie != null && !bonusRolled) {
          state = state.rollBonus(plan.bonusDie!);
          bonusRolled = true;
        }
      }

      expect(state.mustPlayBonus, isFalse);
      expect(
        state
            .completeTurn(reservePlacements: plan.reservePlacements)
            .currentPlayer,
        PlayerSide.black,
      );
    });

    test('rejects invalid dice input', () {
      expect(
        () => BotPlanner.planTurn(
          turnState: GameState.newGame(),
          dice: const [1],
          difficulty: BotDifficulty.novice,
          random: Random(1),
        ),
        throwsArgumentError,
      );
    });
  });
}
