import 'dart:math' as math;

import 'board.dart';
import 'dice.dart';
import 'game.dart';

enum BotDifficulty {
  novice('Новичок', 'Случайные допустимые ходы с небольшой паузой.'),
  experienced(
    'Опытный',
    'Ищет выгодные комбинации ходов и оценивает позицию.',
  );

  const BotDifficulty(this.label, this.description);

  final String label;
  final String description;
}

class BotTurnPlan {
  BotTurnPlan({
    required List<LegalMove> moves,
    required List<Cell> reservePlacements,
    this.bonusDie,
  }) : moves = List.unmodifiable(moves),
       reservePlacements = List.unmodifiable(reservePlacements);

  final List<LegalMove> moves;
  final int? bonusDie;
  final List<Cell> reservePlacements;
}

class BotPlanner {
  static const _beamWidth = 40;
  static const _winScore = 1000000000.0;

  static BotTurnPlan planTurn({
    required GameState turnState,
    required List<int> dice,
    required BotDifficulty difficulty,
    required math.Random random,
  }) {
    if (dice.length != 2 || dice.any((die) => die < 1 || die > 6)) {
      throw ArgumentError.value(dice, 'dice', 'Expected two dice from 1 to 6.');
    }

    return switch (difficulty) {
      BotDifficulty.novice => _randomPlan(turnState, random),
      BotDifficulty.experienced => _searchPlan(turnState, dice, random),
    };
  }

  static BotTurnPlan _randomPlan(GameState turnState, math.Random random) {
    var state = turnState;
    final moves = <LegalMove>[];
    int? bonusDie;

    while (state.winner == null) {
      if (state.canRollBonus) {
        if (!state.mustPlayBonus) {
          break;
        }
        bonusDie = Dice.rollOne(random: random);
        state = state.rollBonus(bonusDie);
      }

      final legalMoves = state.legalMoves;
      if (legalMoves.isEmpty) {
        break;
      }

      final move = legalMoves[random.nextInt(legalMoves.length)];
      moves.add(move);
      state = _applyMove(state, move);
    }

    return BotTurnPlan(
      moves: moves,
      bonusDie: bonusDie,
      reservePlacements: _reservePlacements(state, random: random),
    );
  }

  static BotTurnPlan _searchPlan(
    GameState turnState,
    List<int> dice,
    math.Random random,
  ) {
    final side = turnState.currentPlayer;
    final rolledBonusDie = dice[0] == dice[1]
        ? Dice.rollOne(random: random)
        : null;
    var frontier = <_SearchNode>[
      _SearchNode(
        state: turnState,
        moves: const [],
        bonusDie: null,
        captureReward: 0,
      ),
    ];
    _CompletedPlan? best;

    void consider(_SearchNode node) {
      var completedState = node.state;
      final placements = completedState.winner == null
          ? _reservePlacements(completedState)
          : const <Cell>[];
      if (completedState.winner == null) {
        completedState = completedState.completeTurn(
          reservePlacements: placements,
        );
      }
      final score =
          evaluatePosition(completedState, side) + node.captureReward;
      final currentBest = best;
      if (currentBest == null || score > currentBest.score) {
        best = _CompletedPlan(
          score: score,
          plan: BotTurnPlan(
            moves: node.moves,
            bonusDie: node.bonusDie,
            reservePlacements: placements,
          ),
        );
      }
    }

    for (var depth = 0; depth < 3 && frontier.isNotEmpty; depth++) {
      final next = <_SearchNode>[];
      for (final node in frontier) {
        if (node.state.winner != null) {
          consider(node);
          continue;
        }

        var state = node.state;
        var bonusDie = node.bonusDie;
        if (state.canRollBonus) {
          if (!state.mustPlayBonus || rolledBonusDie == null) {
            consider(node);
            continue;
          }
          state = state.rollBonus(rolledBonusDie);
          bonusDie = rolledBonusDie;
        }

        final legalMoves = state.legalMoves;
        if (legalMoves.isEmpty) {
          consider(
            _SearchNode(
              state: state,
              moves: node.moves,
              bonusDie: bonusDie,
              captureReward: node.captureReward,
            ),
          );
          continue;
        }

        for (final move in legalMoves) {
          final capturedCount = state
              .at(move.destination)
              .where((shard) => shard.owner == side.opponent)
              .length;
          final nextState = _applyMove(state, move);
          final candidate = _SearchNode(
            state: nextState,
            moves: [...node.moves, move],
            bonusDie: bonusDie,
            captureReward:
                node.captureReward + _captureReward(capturedCount),
          );
          if (nextState.winner != null || candidate.moves.length == 3) {
            consider(candidate);
          } else {
            next.add(candidate);
          }
        }
      }

      next.sort((a, b) {
        final scoreA =
            evaluatePosition(a.state, side) + a.captureReward;
        final scoreB =
            evaluatePosition(b.state, side) + b.captureReward;
        return scoreB.compareTo(scoreA);
      });
      frontier = next.take(_beamWidth).toList();
    }

    final result = best;
    if (result == null) {
      throw StateError('The bot could not find a legal turn plan.');
    }
    return result.plan;
  }

  static double evaluatePosition(GameState state, PlayerSide perspective) {
    final winner = state.winner;
    if (winner == perspective) {
      return _winScore;
    }
    if (winner == perspective.opponent) {
      return -_winScore;
    }

    var score =
        (state.shardCount(perspective) -
            state.shardCount(perspective.opponent)) *
        60.0;

    for (final entry in state.stacks.entries) {
      final owner = entry.value.first.owner!;
      final sign = owner == perspective ? 1.0 : -1.0;
      final cell = entry.key;

      if (Board.redCells.contains(cell)) {
        score += sign * 400;
      }

      if (cell.row == Board.goalRow(perspective)) {
        score += sign * 2500;
      }

      final progress = owner == PlayerSide.white
          ? cell.row - Board.homeRow(PlayerSide.white)
          : Board.homeRow(PlayerSide.black) - cell.row;
      score += sign * progress * 8;
    }

    if (state.currentPlayer == perspective) {
      score += state.pendingReserveCount * 150;
    }

    return score;
  }

  static GameState _applyMove(GameState state, LegalMove move) =>
      state.move(
        shardId: move.shardId,
        direction: move.direction,
        distance: move.distance,
      );

  static double _captureReward(int capturedCount) =>
      capturedCount == 0
      ? 0
      : capturedCount * 600 + capturedCount * capturedCount * 150;

  static List<Cell> _reservePlacements(
    GameState state, {
    math.Random? random,
  }) {
    if (state.pendingReserveCount == 0 || state.winner != null) {
      return const [];
    }

    final freeCells = Board.cellsInRow(Board.homeRow(state.currentPlayer))
        .where((cell) => !state.stacks.containsKey(cell))
        .toList();
    if (random != null) {
      freeCells.shuffle(random);
    }
    final placementCount = math.min(state.pendingReserveCount, freeCells.length);
    return freeCells.take(placementCount).toList(growable: false);
  }
}

class _SearchNode {
  _SearchNode({
    required this.state,
    required this.moves,
    required this.bonusDie,
    required this.captureReward,
  });

  final GameState state;
  final List<LegalMove> moves;
  final int? bonusDie;
  final double captureReward;
}

class _CompletedPlan {
  const _CompletedPlan({required this.score, required this.plan});

  final double score;
  final BotTurnPlan plan;
}
