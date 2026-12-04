enum HexDirection {
  east(1, 0),
  west(-1, 0),
  northEast(1, -1),
  northWest(0, -1),
  southEast(0, 1),
  southWest(-1, 1);

  const HexDirection(this.qChange, this.rowChange);

  final int qChange;
  final int rowChange;
}

class Cell {
  const Cell(this.row, this.column);

  final int row;
  final int column;

  int get axialQ => column - ((row - 1) ~/ 2) + (row == 1 || row == 17 ? 2 : 0);

  static Cell fromAxial(int q, int rowIndex) {
    final row = rowIndex + 1;
    final capOffset = row == 1 || row == 17 ? 2 : 0;
    return Cell(row, q + (rowIndex ~/ 2) - capOffset);
  }

  @override
  bool operator ==(Object other) =>
      other is Cell && other.row == row && other.column == column;

  @override
  int get hashCode => Object.hash(row, column);

  @override
  String toString() => 'Cell($row, $column)';
}

abstract final class Board {
  static const rowCount = 17;
  static const _shortRowLength = 7;
  static const _longRowLength = 10;

  static final redCells = Set<Cell>.unmodifiable({
    const Cell(8, 9),
    const Cell(9, 0),
    const Cell(10, 9),
  });

  static bool contains(Cell cell) {
    if (cell.row < 1 || cell.row > rowCount || cell.column < 0) {
      return false;
    }

    final length = cell.row == 1 || cell.row == rowCount
        ? _shortRowLength
        : _longRowLength;
    return cell.column < length;
  }

  static List<Cell> cellsInRow(int row) {
    if (row < 1 || row > rowCount) {
      throw RangeError.range(row, 1, rowCount, 'row');
    }

    final length = row == 1 || row == rowCount
        ? _shortRowLength
        : _longRowLength;
    return List<Cell>.unmodifiable(
      List.generate(length, (column) => Cell(row, column)),
    );
  }

  static int homeRow(PlayerSide side) => side == PlayerSide.white ? 2 : 16;

  static int goalRow(PlayerSide side) => side == PlayerSide.white ? 17 : 1;

  static List<Cell>? trace(Cell start, HexDirection direction, int distance) {
    if (distance < 1) {
      throw RangeError.range(distance, 1, null, 'distance');
    }
    if (!contains(start)) {
      return null;
    }

    var q = start.axialQ;
    var rowIndex = start.row - 1;
    final path = <Cell>[];
    for (var step = 0; step < distance; step++) {
      q += direction.qChange;
      rowIndex += direction.rowChange;
      final next = Cell.fromAxial(q, rowIndex);
      if (!contains(next)) {
        return null;
      }
      path.add(next);
    }
    return List<Cell>.unmodifiable(path);
  }
}

enum PlayerSide {
  white,
  black;

  PlayerSide get opponent => this == white ? black : white;
}
