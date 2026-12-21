import 'game_mode.dart';

class Cell {
  final int row;
  final int col;
  bool hasMine;
  int adjacentMines;
  bool isRevealed;
  bool isFlagged;
  PlayerSide? claimedBy;
  bool exploded;

  Cell({
    required this.row,
    required this.col,
    this.hasMine = false,
    this.adjacentMines = 0,
    this.isRevealed = false,
    this.isFlagged = false,
    this.claimedBy,
    this.exploded = false,
  });

  bool get isClaimed => claimedBy != null;

  bool get isOpenOrClaimed => isRevealed || claimedBy != null;
}

class GridPoint {
  final int row;
  final int col;

  const GridPoint(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GridPoint && row == other.row && col == other.col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row, $col)';
}
