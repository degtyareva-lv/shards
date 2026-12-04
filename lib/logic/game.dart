import 'board.dart';

class Shard {
  const Shard({required this.id, required this.owner});

  final int id;
  final PlayerSide? owner;

  Shard withOwner(PlayerSide? newOwner) => Shard(id: id, owner: newOwner);
}

class LegalMove {
  const LegalMove({
    required this.shardId,
    required this.source,
    required this.destination,
    required this.direction,
    required this.distance,
    required this.path,
  });

  final int shardId;
  final Cell source;
  final Cell destination;
  final HexDirection direction;
  final int distance;
  final List<Cell> path;
}

class _TurnProgress {
  _TurnProgress({
    required this.dice,
    required this.remainingDice,
    required this.isSingleShardTurn,
    required this.startCells,
    this.initialMovesCompleted = 0,
    this.frozenSource,
    this.movedShardIds = const {},
    this.frozenShardIds = const {},
    this.pendingReserve = const [],
    this.bonusDistance,
    this.bonusCompleted = false,
  });

  final List<int> dice;
  final List<int> remainingDice;
  final bool isSingleShardTurn;
  final Set<Cell> startCells;
  final int initialMovesCompleted;
  final Cell? frozenSource;
  final Set<int> movedShardIds;
  final Set<int> frozenShardIds;
  final List<Shard> pendingReserve;
  final int? bonusDistance;
  final bool bonusCompleted;

  _TurnProgress copyWith({
    List<int>? remainingDice,
    int? initialMovesCompleted,
    Cell? frozenSource,
    bool clearFrozenSource = false,
    Set<int>? movedShardIds,
    Set<int>? frozenShardIds,
    List<Shard>? pendingReserve,
    int? bonusDistance,
    bool clearBonusDistance = false,
    bool? bonusCompleted,
  }) {
    return _TurnProgress(
      dice: dice,
      remainingDice: List.unmodifiable(remainingDice ?? this.remainingDice),
      isSingleShardTurn: isSingleShardTurn,
      startCells: Set.unmodifiable(startCells),
      initialMovesCompleted:
          initialMovesCompleted ?? this.initialMovesCompleted,
      frozenSource: clearFrozenSource
          ? null
          : frozenSource ?? this.frozenSource,
      movedShardIds: Set.unmodifiable(movedShardIds ?? this.movedShardIds),
      frozenShardIds: Set.unmodifiable(frozenShardIds ?? this.frozenShardIds),
      pendingReserve: List.unmodifiable(pendingReserve ?? this.pendingReserve),
      bonusDistance: clearBonusDistance
          ? null
          : bonusDistance ?? this.bonusDistance,
      bonusCompleted: bonusCompleted ?? this.bonusCompleted,
    );
  }
}

Map<String, dynamic> _jsonObject(Object? value, String name) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('Saved $name must be an object.');
}

List<Object?> _jsonList(Object? value, String name) {
  if (value is List<Object?>) {
    return value;
  }
  throw FormatException('Saved $name must be a list.');
}

int _decodeInt(Object? value, String name) {
  if (value is int) {
    return value;
  }
  throw FormatException('Saved $name must be an integer.');
}

bool _decodeBool(Object? value, String name) {
  if (value is bool) {
    return value;
  }
  throw FormatException('Saved $name must be a boolean.');
}

PlayerSide _decodeSide(Object? value) {
  if (value is String) {
    for (final side in PlayerSide.values) {
      if (side.name == value) {
        return side;
      }
    }
  }
  throw const FormatException('Saved player side is invalid.');
}

Cell _decodeCell(Object? value) {
  final coordinates = _jsonList(value, 'cell');
  if (coordinates.length != 2) {
    throw const FormatException('Saved cell must have two coordinates.');
  }
  final cell = Cell(
    _decodeInt(coordinates[0], 'cell row'),
    _decodeInt(coordinates[1], 'cell column'),
  );
  if (!Board.contains(cell)) {
    throw const FormatException('Saved cell is outside the board.');
  }
  return cell;
}

List<int> _decodeIntList(Object? value, String name) => [
  for (final item in _jsonList(value, name)) _decodeInt(item, name),
];

List<Cell> _decodeCells(Object? value, String name) => [
  for (final item in _jsonList(value, name)) _decodeCell(item),
];

List<Shard> _decodeShards(Object? value, String name) => [
  for (final item in _jsonList(value, name))
    _decodeShard(_jsonObject(item, name)),
];

Shard _decodeShard(Map<String, dynamic> json) {
  final ownerValue = json['owner'];
  return Shard(
    id: _decodeInt(json['id'], 'shard id'),
    owner: ownerValue == null ? null : _decodeSide(ownerValue),
  );
}

List<Object?> _encodeCell(Cell cell) => [cell.row, cell.column];

List<Map<String, Object?>> _encodeShards(List<Shard> shards) => [
  for (final shard in shards) {'id': shard.id, 'owner': shard.owner?.name},
];

class GameState {
  GameState._({
    required Map<Cell, List<Shard>> stacks,
    required List<Shard> reserve,
    required this.currentPlayer,
    required _TurnProgress? turn,
    required this.winner,
  }) : _stacks = Map.unmodifiable({
         for (final entry in stacks.entries)
           if (entry.value.isNotEmpty)
             entry.key: List<Shard>.unmodifiable(entry.value),
       }),
       // ignore: prefer_initializing_formals
       _turn = turn,
       reserve = List.unmodifiable(reserve);

  factory GameState.newGame() {
    final stacks = <Cell, List<Shard>>{};
    for (var column = 0; column < 10; column++) {
      stacks[Cell(2, column)] = [
        Shard(id: column + 1, owner: PlayerSide.white),
      ];
      stacks[Cell(16, column)] = [
        Shard(id: column + 11, owner: PlayerSide.black),
      ];
    }

    return GameState._(
      stacks: stacks,
      reserve: [for (var id = 21; id <= 30; id++) Shard(id: id, owner: null)],
      currentPlayer: PlayerSide.white,
      turn: null,
      winner: null,
    );
  }

  factory GameState.fromPosition({
    required Map<Cell, List<Shard>> stacks,
    required List<Shard> reserve,
    PlayerSide currentPlayer = PlayerSide.white,
  }) {
    _validatePosition(stacks, reserve);
    return GameState._(
      stacks: stacks,
      reserve: reserve,
      currentPlayer: currentPlayer,
      turn: null,
      winner: _findWinner(stacks),
    );
  }

  factory GameState.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported saved game version.');
    }

    final stacks = <Cell, List<Shard>>{};
    for (final entry in _jsonList(json['stacks'], 'stacks')) {
      final stack = _jsonObject(entry, 'stack');
      final cell = _decodeCell(stack['cell']);
      if (stacks.containsKey(cell)) {
        throw const FormatException('A saved position repeats a cell.');
      }
      stacks[cell] = _decodeShards(stack['shards'], 'shards');
    }
    final reserve = _decodeShards(json['reserve'], 'reserve');
    _validatePosition(stacks, reserve);
    final currentPlayer = _decodeSide(json['currentPlayer']);

    _TurnProgress? turn;
    final encodedTurn = json['turn'];
    if (encodedTurn != null) {
      final data = _jsonObject(encodedTurn, 'turn');
      final dice = _decodeIntList(data['dice'], 'dice');
      final remainingDice = _decodeIntList(
        data['remainingDice'],
        'remainingDice',
      );
      if (dice.length != 2 ||
          dice.any((die) => die < 1 || die > 6) ||
          remainingDice.any((die) => die < 1 || die > 6)) {
        throw const FormatException('Saved dice values must be from 1 to 6.');
      }
      final pendingReserve = _decodeShards(
        data['pendingReserve'],
        'pendingReserve',
      );
      final shardIds = {
        ...stacks.values.expand((stack) => stack).map((shard) => shard.id),
        ...reserve.map((shard) => shard.id),
      };
      if (pendingReserve.any((shard) => !shardIds.add(shard.id)) ||
          pendingReserve.any((shard) => shard.owner != currentPlayer)) {
        throw const FormatException('Invalid shards in the saved reserve.');
      }
      final initialMovesCompleted = _decodeInt(
        data['initialMovesCompleted'],
        'initialMovesCompleted',
      );
      if (initialMovesCompleted < 0 || initialMovesCompleted > 3) {
        throw const FormatException('Invalid saved turn progress.');
      }
      final bonusDistance = data['bonusDistance'] == null
          ? null
          : _decodeInt(data['bonusDistance'], 'bonusDistance');
      if (bonusDistance != null && (bonusDistance < 1 || bonusDistance > 6)) {
        throw const FormatException('Invalid saved bonus die.');
      }

      turn = _TurnProgress(
        dice: List.unmodifiable(dice),
        remainingDice: List.unmodifiable(remainingDice),
        isSingleShardTurn: _decodeBool(
          data['isSingleShardTurn'],
          'isSingleShardTurn',
        ),
        startCells: Set.unmodifiable(
          _decodeCells(data['startCells'], 'startCells'),
        ),
        initialMovesCompleted: initialMovesCompleted,
        frozenSource: data['frozenSource'] == null
            ? null
            : _decodeCell(data['frozenSource']),
        movedShardIds: Set.unmodifiable(
          _decodeIntList(data['movedShardIds'], 'movedShardIds'),
        ),
        frozenShardIds: Set.unmodifiable(
          _decodeIntList(data['frozenShardIds'], 'frozenShardIds'),
        ),
        pendingReserve: List.unmodifiable(pendingReserve),
        bonusDistance: bonusDistance,
        bonusCompleted: _decodeBool(data['bonusCompleted'], 'bonusCompleted'),
      );
    }

    return GameState._(
      stacks: stacks,
      reserve: reserve,
      currentPlayer: currentPlayer,
      turn: turn,
      winner: _findWinner(stacks),
    );
  }

  final Map<Cell, List<Shard>> _stacks;
  final List<Shard> reserve;
  final PlayerSide currentPlayer;
  final _TurnProgress? _turn;
  final PlayerSide? winner;

  Map<Cell, List<Shard>> get stacks => _stacks;

  List<int> get remainingDistances => List.unmodifiable(
    _turn == null ? const <int>[] : _availableDistances(_turn),
  );

  int get reserveCount => reserve.length;

  bool get canRollBonus {
    final turn = _turn;
    return winner == null &&
        turn != null &&
        !turn.isSingleShardTurn &&
        turn.dice[0] == turn.dice[1] &&
        turn.initialMovesCompleted == 2 &&
        turn.remainingDice.isEmpty &&
        turn.bonusDistance == null;
  }

  bool get mustPlayBonus {
    final turn = _turn;
    return canRollBonus &&
        _legalMovesFor(turn!, const [1, 2, 3, 4, 5, 6]).isNotEmpty;
  }

  int get pendingReserveCount => _turn?.pendingReserve.length ?? 0;

  int shardCount(PlayerSide side) => _stacks.values
      .expand((stack) => stack)
      .where((shard) => shard.owner == side)
      .length;

  List<Shard> at(Cell cell) => _stacks[cell] ?? const [];

  Map<String, Object?> toJson() {
    final turn = _turn;
    return {
      'version': 1,
      'stacks': [
        for (final entry in _stacks.entries)
          {
            'cell': _encodeCell(entry.key),
            'shards': _encodeShards(entry.value),
          },
      ],
      'reserve': _encodeShards(reserve),
      'currentPlayer': currentPlayer.name,
      'turn': turn == null
          ? null
          : {
              'dice': turn.dice,
              'remainingDice': turn.remainingDice,
              'isSingleShardTurn': turn.isSingleShardTurn,
              'startCells': [
                for (final cell in turn.startCells) _encodeCell(cell),
              ],
              'initialMovesCompleted': turn.initialMovesCompleted,
              'frozenSource': turn.frozenSource == null
                  ? null
                  : _encodeCell(turn.frozenSource!),
              'movedShardIds': turn.movedShardIds.toList(),
              'frozenShardIds': turn.frozenShardIds.toList(),
              'pendingReserve': _encodeShards(turn.pendingReserve),
              'bonusDistance': turn.bonusDistance,
              'bonusCompleted': turn.bonusCompleted,
            },
    };
  }

  bool hasMovedThisTurn(int shardId) =>
      _turn?.movedShardIds.contains(shardId) ?? false;

  bool isFrozen(int shardId) {
    final turn = _turn;
    if (turn == null) {
      return false;
    }
    if (turn.frozenShardIds.contains(shardId)) {
      return true;
    }
    return turn.frozenSource != null &&
        at(turn.frozenSource!).any((shard) => shard.id == shardId);
  }

  List<LegalMove> get legalMoves {
    final turn = _turn;
    if (turn == null || winner != null) {
      return const [];
    }

    return _legalMovesFor(turn, _availableDistances(turn));
  }

  List<LegalMove> _legalMovesFor(_TurnProgress turn, Iterable<int> distances) {
    final moves = <LegalMove>[];
    for (final entry in _stacks.entries) {
      if (!entry.value.any((shard) => shard.owner == currentPlayer)) {
        continue;
      }
      for (final shard in entry.value) {
        if (shard.owner != currentPlayer ||
            turn.movedShardIds.contains(shard.id) ||
            turn.frozenShardIds.contains(shard.id) ||
            turn.frozenSource == entry.key) {
          continue;
        }

        for (final distance in distances.toSet()) {
          for (final direction in HexDirection.values) {
            final path = Board.trace(entry.key, direction, distance);
            if (path == null) {
              continue;
            }

            final destination = path.last;
            final destinationStack = at(destination);
            if (Board.redCells.contains(destination) &&
                destinationStack.any((piece) => piece.owner == currentPlayer)) {
              continue;
            }

            moves.add(
              LegalMove(
                shardId: shard.id,
                source: entry.key,
                destination: destination,
                direction: direction,
                distance: distance,
                path: path,
              ),
            );
          }
        }
      }
    }
    return List.unmodifiable(moves);
  }

  GameState beginTurn({required int dieOne, required int dieTwo}) {
    if (winner != null) {
      throw StateError('The game is already over.');
    }
    if (_turn != null) {
      throw StateError('The current turn has already started.');
    }
    _validateDie(dieOne);
    _validateDie(dieTwo);

    final startCells = _stacks.entries
        .where(
          (entry) => entry.value.any((shard) => shard.owner == currentPlayer),
        )
        .map((entry) => entry.key)
        .toSet();
    if (startCells.isEmpty) {
      throw StateError('The current player has no shards on the board.');
    }

    return _copy(
      turn: _TurnProgress(
        dice: [dieOne, dieTwo],
        remainingDice: [dieOne, dieTwo],
        isSingleShardTurn: shardCount(currentPlayer) == 1,
        startCells: startCells,
      ),
    );
  }

  GameState rollBonus(int die) {
    _validateDie(die);
    final turn = _requiredTurn;
    if (turn.isSingleShardTurn ||
        turn.dice[0] != turn.dice[1] ||
        turn.initialMovesCompleted != 2 ||
        turn.remainingDice.isNotEmpty ||
        turn.bonusDistance != null) {
      throw StateError('A bonus die is not available now.');
    }
    return _copy(turn: turn.copyWith(bonusDistance: die));
  }

  GameState move({
    required int shardId,
    required HexDirection direction,
    required int distance,
  }) {
    final turn = _requiredTurn;
    final matchingMoves = legalMoves.where(
      (move) =>
          move.shardId == shardId &&
          move.direction == direction &&
          move.distance == distance,
    );
    if (matchingMoves.isEmpty) {
      throw StateError('This shard cannot make that move now.');
    }
    final selected = matchingMoves.first;

    final sourceStack = List<Shard>.of(at(selected.source));
    final movingShardIndex = sourceStack.indexWhere(
      (shard) => shard.id == shardId,
    );
    final movingShard = sourceStack.removeAt(movingShardIndex);
    final destinationStack = List<Shard>.of(at(selected.destination));
    final captured = destinationStack
        .where((shard) => shard.owner == currentPlayer.opponent)
        .toList();
    destinationStack
      ..removeWhere((shard) => shard.owner == currentPlayer.opponent)
      ..addAll(captured.map((shard) => shard.withOwner(currentPlayer)))
      ..add(movingShard);

    final updatedStacks = Map<Cell, List<Shard>>.of(_stacks);
    if (sourceStack.isEmpty) {
      updatedStacks.remove(selected.source);
    } else {
      updatedStacks[selected.source] = sourceStack;
    }
    updatedStacks[selected.destination] = destinationStack;

    final capturedIds = captured.map((shard) => shard.id).toSet();
    final isFirstMove = turn.initialMovesCompleted == 0;
    final frozenSource = isFirstMove && turn.startCells.length > 1
        ? selected.source
        : null;
    final frozenIds = {...turn.frozenShardIds, ...capturedIds};
    final movedIds = {...turn.movedShardIds, shardId};

    final isBonusMove =
        turn.bonusDistance != null &&
        turn.initialMovesCompleted >= 2 &&
        !turn.bonusCompleted;
    final nextRemainingDice = List<int>.of(turn.remainingDice);
    var initialMovesCompleted = turn.initialMovesCompleted;
    var bonusCompleted = turn.bonusCompleted;
    if (isBonusMove) {
      bonusCompleted = true;
    } else {
      initialMovesCompleted++;
      if (turn.isSingleShardTurn) {
        nextRemainingDice.clear();
      } else {
        nextRemainingDice.remove(distance);
      }
    }

    var nextReserve = reserve;
    final pendingReserve = List<Shard>.of(turn.pendingReserve);
    if (Board.redCells.contains(selected.destination) && reserve.isNotEmpty) {
      final reward = reserve.first.withOwner(currentPlayer);
      nextReserve = reserve.sublist(1);
      pendingReserve.add(reward);
    }

    final nextTurn = turn.copyWith(
      remainingDice: nextRemainingDice,
      initialMovesCompleted: initialMovesCompleted,
      frozenSource: frozenSource,
      movedShardIds: movedIds,
      frozenShardIds: frozenIds,
      pendingReserve: pendingReserve,
      bonusCompleted: bonusCompleted,
    );

    return GameState._(
      stacks: updatedStacks,
      reserve: nextReserve,
      currentPlayer: currentPlayer,
      turn: nextTurn,
      winner: _findWinner(updatedStacks),
    );
  }

  GameState completeTurn({List<Cell> reservePlacements = const []}) {
    if (winner != null) {
      throw StateError('The game is already over.');
    }
    final turn = _requiredTurn;
    if (mustPlayBonus) {
      throw StateError(
        'A legal bonus move must be played before ending the turn.',
      );
    }
    if (legalMoves.isNotEmpty) {
      throw StateError('A legal move is still available.');
    }

    final homeRow = Board.cellsInRow(Board.homeRow(currentPlayer));
    final freeCells = homeRow
        .where((cell) => !_stacks.containsKey(cell))
        .toSet();
    final placementCount = turn.pendingReserve.length < freeCells.length
        ? turn.pendingReserve.length
        : freeCells.length;
    if (reservePlacements.length != placementCount) {
      throw ArgumentError.value(
        reservePlacements,
        'reservePlacements',
        'Provide one free home-row cell for each placeable reserve shard.',
      );
    }
    if (reservePlacements.toSet().length != reservePlacements.length ||
        reservePlacements.any(
          (cell) => !freeCells.contains(cell) || !homeRow.contains(cell),
        )) {
      throw ArgumentError.value(
        reservePlacements,
        'reservePlacements',
        'Each destination must be a different empty cell in your home row.',
      );
    }

    final updatedStacks = Map<Cell, List<Shard>>.of(_stacks);
    for (var index = 0; index < placementCount; index++) {
      updatedStacks[reservePlacements[index]] = [turn.pendingReserve[index]];
    }
    final unplacedShards = turn.pendingReserve.skip(placementCount);

    return GameState._(
      stacks: updatedStacks,
      reserve: [
        ...reserve,
        ...unplacedShards.map((shard) => shard.withOwner(null)),
      ],
      currentPlayer: currentPlayer.opponent,
      turn: null,
      winner: _findWinner(updatedStacks),
    );
  }

  _TurnProgress get _requiredTurn {
    final turn = _turn;
    if (turn == null) {
      throw StateError('Start a turn before making a move.');
    }
    return turn;
  }

  List<int> _availableDistances(_TurnProgress turn) {
    if (turn.isSingleShardTurn) {
      return turn.initialMovesCompleted == 0 ? turn.dice : const [];
    }
    if (turn.bonusDistance != null) {
      return turn.bonusCompleted ? const [] : [turn.bonusDistance!];
    }
    return turn.remainingDice;
  }

  GameState _copy({_TurnProgress? turn}) {
    return GameState._(
      stacks: _stacks,
      reserve: reserve,
      currentPlayer: currentPlayer,
      turn: turn ?? _turn,
      winner: winner,
    );
  }

  static void _validateDie(int die) {
    if (die < 1 || die > 6) {
      throw RangeError.range(die, 1, 6, 'die');
    }
  }

  static void _validatePosition(
    Map<Cell, List<Shard>> stacks,
    List<Shard> reserve,
  ) {
    final ids = <int>{};
    for (final entry in stacks.entries) {
      if (!Board.contains(entry.key) || entry.value.isEmpty) {
        throw ArgumentError(
          'Every board stack must be non-empty and on board.',
        );
      }
      final owner = entry.value.first.owner;
      if (owner == null || entry.value.any((shard) => shard.owner != owner)) {
        throw ArgumentError('A stack must contain shards of only one owner.');
      }
      for (final shard in entry.value) {
        if (!ids.add(shard.id)) {
          throw ArgumentError('Shard ids must be unique.');
        }
      }
    }
    for (final shard in reserve) {
      if (shard.owner != null || !ids.add(shard.id)) {
        throw ArgumentError(
          'Reserve shards must be neutral and have unique ids.',
        );
      }
    }
  }

  static PlayerSide? _findWinner(Map<Cell, List<Shard>> stacks) {
    for (final side in PlayerSide.values) {
      final allShards = stacks.values.expand((stack) => stack);
      final enemyCount = allShards
          .where((shard) => shard.owner == side.opponent)
          .length;
      if (enemyCount == 0 && allShards.any((shard) => shard.owner == side)) {
        return side;
      }

      final goalCells = Board.cellsInRow(Board.goalRow(side));
      if (goalCells.every(
        (cell) => stacks[cell]?.any((shard) => shard.owner == side) ?? false,
      )) {
        return side;
      }
    }
    return null;
  }
}
