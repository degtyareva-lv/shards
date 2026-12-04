import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:shards/logic/board.dart';
import 'package:shards/logic/dice.dart';
import 'package:shards/logic/game.dart';

Shard white(int id) => Shard(id: id, owner: PlayerSide.white);
Shard black(int id) => Shard(id: id, owner: PlayerSide.black);

GameState position({
  Map<Cell, List<Shard>> stacks = const {},
  int reserveCount = 10,
  PlayerSide currentPlayer = PlayerSide.white,
}) {
  return GameState.fromPosition(
    stacks: stacks,
    reserve: [
      for (var index = 0; index < reserveCount; index++)
        Shard(id: 100 + index, owner: null),
    ],
    currentPlayer: currentPlayer,
  );
}

void main() {
  test('saved game round-trips the active turn and frozen shards', () {
    final game = GameState.fromPosition(
      stacks: {
        const Cell(2, 2): [white(1), white(2)],
        const Cell(2, 4): [white(3)],
        const Cell(16, 5): [black(4)],
      },
      reserve: [for (var id = 100; id < 102; id++) Shard(id: id, owner: null)],
    ).beginTurn(dieOne: 1, dieTwo: 2);
    final move = game.legalMoves.firstWhere((move) => move.shardId == 1);
    final moved = game.move(
      shardId: move.shardId,
      direction: move.direction,
      distance: move.distance,
    );

    final restored = GameState.fromJson(
      jsonDecode(jsonEncode(moved.toJson())) as Map<String, dynamic>,
    );

    expect(restored.toJson(), moved.toJson());
    expect(restored.isFrozen(2), isTrue);
    expect(restored.remainingDistances, [2]);
    expect(restored.legalMoves, isNotEmpty);
  });

  group('board geometry', () {
    test('rolls two ordinary dice and a single bonus die in range', () {
      final pair = Dice.rollTwo(random: Random(31));

      expect(pair, hasLength(2));
      expect(pair.every((die) => die >= 1 && die <= 6), isTrue);
      expect(Dice.rollOne(random: Random(19)), inInclusiveRange(1, 6));
    });

    test('has 17 rows with short ends and exactly three red cells', () {
      expect(Board.rowCount, 17);
      expect(
        List.generate(
          Board.rowCount,
          (index) => Board.cellsInRow(index + 1).length,
        ),
        [7, ...List<int>.filled(15, 10), 7],
      );
      expect(Board.redCells, {
        const Cell(8, 9),
        const Cell(9, 0),
        const Cell(10, 9),
      });
      expect(Board.contains(const Cell(1, 7)), isFalse);
      expect(Board.contains(const Cell(17, 7)), isFalse);
      expect(Board.contains(const Cell(8, 10)), isFalse);
    });

    test('traces straight paths in all six hex directions', () {
      const start = Cell(9, 4);
      for (final direction in HexDirection.values) {
        final path = Board.trace(start, direction, 2);
        expect(path, isNotNull);
        expect(path, hasLength(2));
        expect(path!.toSet(), hasLength(2));
      }

      expect(Board.trace(const Cell(1, 0), HexDirection.west, 1), isNull);
      expect(
        () => Board.trace(const Cell(6, 2), HexDirection.east, 0),
        throwsRangeError,
      );
    });

    test('connects the centered short end rows to their neighboring rows', () {
      expect(Board.trace(const Cell(1, 0), HexDirection.southEast, 1), [
        const Cell(2, 2),
      ]);
      expect(Board.trace(const Cell(1, 0), HexDirection.southWest, 1), [
        const Cell(2, 1),
      ]);
      expect(Board.trace(const Cell(16, 1), HexDirection.southEast, 1), [
        const Cell(17, 0),
      ]);
      expect(Board.trace(const Cell(16, 2), HexDirection.southWest, 1), [
        const Cell(17, 0),
      ]);
    });

    test('initial setup gives each player ten shards and ten in reserve', () {
      final game = GameState.newGame();

      expect(game.shardCount(PlayerSide.white), 10);
      expect(game.shardCount(PlayerSide.black), 10);
      expect(game.reserveCount, 10);
      expect(game.stacks, hasLength(20));
      expect(
        Board.cellsInRow(2)
            .every((cell) => game.at(cell).single.owner == PlayerSide.white),
        isTrue,
      );
      expect(
        Board.cellsInRow(16)
            .every((cell) => game.at(cell).single.owner == PlayerSide.black),
        isTrue,
      );
      expect(game.winner, isNull);
    });
  });

  group('turns and movement', () {
    test(
      'requires die values from one to six and rejects an unfinished turn',
      () {
        final game = position(
          stacks: {
            const Cell(6, 2): [white(1)],
            const Cell(8, 2): [white(2)],
            const Cell(15, 2): [black(3)],
          },
        );

        expect(() => game.beginTurn(dieOne: 0, dieTwo: 2), throwsRangeError);
        final turn = game.beginTurn(dieOne: 1, dieTwo: 2);
        expect(() => turn.beginTurn(dieOne: 1, dieTwo: 2), throwsStateError);
        expect(() => turn.completeTurn(), throwsStateError);
      },
    );

    test(
      'uses the exact dice distances with different shards and cannot skip',
      () {
        final turn = position(
          stacks: {
            const Cell(6, 2): [white(1)],
            const Cell(8, 2): [white(2)],
            const Cell(15, 2): [black(3)],
          },
        ).beginTurn(dieOne: 1, dieTwo: 2);

        expect(turn.legalMoves.map((move) => move.distance).toSet(), {1, 2});
        final afterFirst = turn.move(
          shardId: 1,
          direction: HexDirection.east,
          distance: 1,
        );
        expect(
          () => afterFirst.move(
            shardId: 1,
            direction: HexDirection.east,
            distance: 2,
          ),
          throwsStateError,
        );
        expect(() => afterFirst.completeTurn(), throwsStateError);
        expect(
          afterFirst.legalMoves.every((move) => move.shardId == 2),
          isTrue,
        );

        final afterSecond = afterFirst.move(
          shardId: 2,
          direction: HexDirection.west,
          distance: 2,
        );
        final ended = afterSecond.completeTurn();
        expect(ended.currentPlayer, PlayerSide.black);
        expect(ended.legalMoves, isEmpty);
      },
    );

    test('freezes remaining shards at the first source if pieces began in multiple cells', () {
      final turn = position(
        stacks: {
          const Cell(6, 2): [white(1), white(2)],
          const Cell(8, 2): [white(3)],
          const Cell(15, 2): [black(4)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 2);

      final afterFirst = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 1,
      );
      expect(afterFirst.legalMoves.any((move) => move.shardId == 2), isFalse);
      expect(afterFirst.isFrozen(2), isTrue);
      expect(afterFirst.legalMoves.any((move) => move.shardId == 3), isTrue);
    });

    test(
      'does not freeze the source when all friendly shards started in one cell',
      () {
        final turn = position(
          stacks: {
            const Cell(6, 2): [white(1), white(2)],
            const Cell(15, 2): [black(3)],
          },
        ).beginTurn(dieOne: 1, dieTwo: 2);

        final afterFirst = turn.move(
          shardId: 1,
          direction: HexDirection.east,
          distance: 1,
        );
        expect(afterFirst.legalMoves.any((move) => move.shardId == 2), isTrue);
      },
    );

    test('one remaining shard chooses one of the two dice only', () {
      final turn = position(
        stacks: {
          const Cell(6, 2): [white(1)],
          const Cell(15, 2): [black(2)],
        },
      ).beginTurn(dieOne: 2, dieTwo: 5);

      expect(turn.legalMoves.map((move) => move.distance).toSet(), {2, 5});
      final afterMove = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 2,
      );
      expect(afterMove.legalMoves, isEmpty);
      expect(afterMove.completeTurn().currentPlayer, PlayerSide.black);
    });

    test('a blocked die is skipped, but a playable die cannot be skipped', () {
      final turn = position(
        stacks: {
          const Cell(1, 0): [white(1)],
          const Cell(16, 5): [black(2)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 6);

      expect(turn.legalMoves, isNotEmpty);
      final afterFirst = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 1,
      );
      expect(afterFirst.legalMoves, isEmpty);
      expect(afterFirst.completeTurn().currentPlayer, PlayerSide.black);
    });
  });

  group('doubles', () {
    test(
      'allows two distinct initial shards and a third shard after a bonus roll',
      () {
        final turn = position(
          stacks: {
            const Cell(5, 1): [white(1)],
            const Cell(8, 1): [white(2)],
            const Cell(11, 1): [white(3)],
            const Cell(15, 2): [black(4)],
          },
        ).beginTurn(dieOne: 2, dieTwo: 2);

        expect(() => turn.rollBonus(3), throwsStateError);
        var state = turn.move(
          shardId: 1,
          direction: HexDirection.east,
          distance: 2,
        );
        expect(state.legalMoves.any((move) => move.shardId == 1), isFalse);
        expect(state.hasMovedThisTurn(1), isTrue);
        expect(state.canRollBonus, isFalse);
        expect(() => state.rollBonus(3), throwsStateError);
        state = state.move(
          shardId: 2,
          direction: HexDirection.east,
          distance: 2,
        );
        expect(state.canRollBonus, isTrue);
        expect(state.mustPlayBonus, isTrue);
        expect(() => state.completeTurn(), throwsStateError);
        expect(() => state.rollBonus(7), throwsRangeError);
        state = state.rollBonus(3);
        expect(state.canRollBonus, isFalse);
        expect(state.legalMoves.every((move) => move.shardId == 3), isTrue);
        state = state.move(
          shardId: 3,
          direction: HexDirection.east,
          distance: 3,
        );
        expect(state.legalMoves, isEmpty);
        expect(state.completeTurn().currentPlayer, PlayerSide.black);
      },
    );

    test('a single shard cannot use a double bonus', () {
      final turn = position(
        stacks: {
          const Cell(6, 2): [white(1)],
          const Cell(15, 2): [black(2)],
        },
      ).beginTurn(dieOne: 2, dieTwo: 2);
      final afterMove = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 2,
      );

      expect(afterMove.legalMoves, isEmpty);
      expect(() => afterMove.rollBonus(4), throwsStateError);
    });

    test(
      'allows ending a double without a bonus when no third shard can move',
      () {
        final turn = position(
          stacks: {
            const Cell(6, 2): [white(1)],
            const Cell(8, 2): [white(2)],
            const Cell(15, 2): [black(3)],
          },
        ).beginTurn(dieOne: 1, dieTwo: 1);
        var state = turn.move(
          shardId: 1,
          direction: HexDirection.east,
          distance: 1,
        );
        state = state.move(
          shardId: 2,
          direction: HexDirection.east,
          distance: 1,
        );

        expect(state.canRollBonus, isTrue);
        expect(state.mustPlayBonus, isFalse);
        expect(state.completeTurn().currentPlayer, PlayerSide.black);
      },
    );

    test('bonus never uses a shard captured by the second move', () {
      final turn = position(
        stacks: {
          const Cell(5, 1): [white(1)],
          const Cell(9, 1): [white(2)],
          const Cell(12, 1): [white(3)],
          const Cell(11, 3): [black(4)],
          const Cell(15, 2): [black(5)],
        },
      ).beginTurn(dieOne: 2, dieTwo: 2);

      var state = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 2,
      );
      state = state.move(
        shardId: 2,
        direction: HexDirection.east,
        distance: 2,
      );

      if (state.canRollBonus) {
        state = state.rollBonus(2);
        expect(
          state.legalMoves.every((move) => move.shardId == 3),
          isTrue,
        );
        expect(state.legalMoves.any((move) => move.shardId == 4), isFalse);
      }
    });
  });

  group('capture and red cells', () {
    test('captures an entire stack, while pieces captured on the first move are frozen', () {
      final turn = position(
        stacks: {
          const Cell(6, 2): [white(1)],
          const Cell(8, 2): [white(2)],
          const Cell(6, 3): [black(3), black(4)],
          const Cell(15, 2): [black(5)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 2);

      final afterCapture = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 1,
      );
      expect(
        afterCapture.at(const Cell(6, 3)).map((shard) => shard.owner).toSet(),
        {PlayerSide.white},
      );
      expect(afterCapture.at(const Cell(6, 3)), hasLength(3));
      expect(afterCapture.legalMoves.any((move) => move.shardId == 3), isFalse);
      expect(afterCapture.legalMoves.any((move) => move.shardId == 4), isFalse);
      expect(afterCapture.isFrozen(3), isTrue);
      expect(afterCapture.legalMoves.any((move) => move.shardId == 2), isTrue);
    });

    test('passing over enemy shards does not capture them', () {
      final turn = position(
        stacks: {
          const Cell(6, 1): [white(1)],
          const Cell(9, 4): [white(2)],
          const Cell(6, 2): [black(3)],
          const Cell(15, 1): [black(4)],
        },
      ).beginTurn(dieOne: 2, dieTwo: 1);

      final afterMove = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 2,
      );
      expect(afterMove.at(const Cell(6, 2)).single.owner, PlayerSide.black);
      expect(afterMove.at(const Cell(6, 3)).single.owner, PlayerSide.white);
    });

    test('cannot stop on a red cell already occupied by friendly shards', () {
      final turn = position(
        stacks: {
          const Cell(9, 1): [white(1)],
          const Cell(9, 0): [white(2)],
          const Cell(15, 2): [black(3)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 2);

      expect(
        turn.legalMoves.where((move) => move.destination == const Cell(9, 0)),
        isEmpty,
      );
    });

    test(
      'stopping on a red cell captures opponents and earns a reserve shard',
      () {
        final turn = position(
          stacks: {
            const Cell(9, 1): [white(1)],
            const Cell(6, 3): [white(2)],
            const Cell(9, 0): [black(3), black(4)],
            const Cell(15, 2): [black(5)],
          },
        ).beginTurn(dieOne: 1, dieTwo: 2);

        var state = turn.move(
          shardId: 1,
          direction: HexDirection.west,
          distance: 1,
        );
        expect(state.reserveCount, 9);
        expect(state.pendingReserveCount, 1);
        expect(state.legalMoves.any((move) => move.shardId == 100), isFalse);
        expect(state.at(const Cell(9, 0)).map((shard) => shard.owner).toSet(), {
          PlayerSide.white,
        });
        expect(state.legalMoves.any((move) => move.shardId == 3), isFalse);

        state = state.move(
          shardId: 2,
          direction: HexDirection.east,
          distance: 2,
        );
        expect(
          () => state.completeTurn(reservePlacements: [const Cell(3, 0)]),
          throwsArgumentError,
        );
        final ended = state.completeTurn(reservePlacements: [const Cell(2, 0)]);
        expect(ended.at(const Cell(2, 0)).single.owner, PlayerSide.white);
        expect(ended.pendingReserveCount, 0);
        expect(ended.reserveCount, 9);
        expect(ended.currentPlayer, PlayerSide.black);
      },
    );

    test('red cell cannot award a shard when the reserve is empty', () {
      final turn = position(
        reserveCount: 0,
        stacks: {
          const Cell(9, 1): [white(1)],
          const Cell(6, 3): [white(2)],
          const Cell(15, 2): [black(3)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 2);

      final state = turn.move(
        shardId: 1,
        direction: HexDirection.west,
        distance: 1,
      );
      expect(state.reserveCount, 0);
      expect(
        state
            .move(shardId: 2, direction: HexDirection.east, distance: 2)
            .completeTurn()
            .currentPlayer,
        PlayerSide.black,
      );
    });
  });

  group('victory', () {
    test('wins when the last opposing shard is captured', () {
      final turn = position(
        stacks: {
          const Cell(6, 2): [white(1)],
          const Cell(8, 2): [white(2)],
          const Cell(6, 3): [black(3), black(4)],
        },
      ).beginTurn(dieOne: 1, dieTwo: 2);

      final result = turn.move(
        shardId: 1,
        direction: HexDirection.east,
        distance: 1,
      );
      expect(result.winner, PlayerSide.white);
      expect(result.legalMoves, isEmpty);
      expect(() => result.completeTurn(), throwsStateError);
    });

    test('wins by occupying every cell in the opponent far row', () {
      final stacks = <Cell, List<Shard>>{
        for (var column = 0; column < 6; column++)
          Cell(17, column): [white(column + 1)],
        const Cell(16, 7): [white(7)],
        const Cell(2, 0): [black(8)],
      };
      final turn = position(stacks: stacks).beginTurn(dieOne: 1, dieTwo: 4);

      final result = turn.move(
        shardId: 7,
        direction: HexDirection.southEast,
        distance: 1,
      );
      expect(result.at(const Cell(17, 6)).single.owner, PlayerSide.white);
      expect(result.winner, PlayerSide.white);
    });
  });
}
