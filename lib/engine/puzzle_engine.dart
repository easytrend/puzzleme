import 'dart:math';
import '../models/puzzle_models.dart';

class PuzzleEngine {
  /// Generates a shuffled list of [gridSize * gridSize] unique tiles.
  /// Guarantees the initial board is NOT already solved.
  static List<PuzzleTile> generateBoard({
    required int gridSize,
    bool enableRotations = false,
    int? seed,
  }) {
    final count = gridSize * gridSize;
    final rng = seed != null ? Random(seed) : Random();
    final tiles = List<PuzzleTile>.generate(
      count,
      (i) => PuzzleTile(
        id: i,
        correctIndex: i,
        rotationQuarters: enableRotations ? rng.nextInt(4) : 0,
      ),
    );

    // Fisher-Yates shuffle until not solved
    do {
      for (var i = tiles.length - 1; i > 0; i--) {
        final j = rng.nextInt(i + 1);
        final temp = tiles[i];
        tiles[i] = tiles[j];
        tiles[j] = temp;
      }
      if (enableRotations && isSolved(tiles)) {
        tiles[0] = tiles[0].copyWith(rotationQuarters: 1);
      }
    } while (isSolved(tiles));

    assert(validateBoard(tiles, gridSize));
    return tiles;
  }

  /// ANY-TILE SWAP: Exchanges tiles at [indexA] and [indexB] regardless of adjacency.
  /// Never removes, duplicates, or leaves any cell empty.
  static List<PuzzleTile> swapTiles(
    List<PuzzleTile> board,
    int indexA,
    int indexB,
  ) {
    if (indexA == indexB ||
        indexA < 0 ||
        indexB < 0 ||
        indexA >= board.length ||
        indexB >= board.length) {
      return board;
    }
    final next = List<PuzzleTile>.from(board);
    final temp = next[indexA];
    next[indexA] = next[indexB];
    next[indexB] = temp;
    return next;
  }

  /// Rotates the tile at [index] by 90 degrees clockwise (or counter-clockwise if [delta] == -1).
  static List<PuzzleTile> rotateTile(
    List<PuzzleTile> board,
    int index, {
    int delta = 1,
  }) {
    if (index < 0 || index >= board.length) return board;
    final next = List<PuzzleTile>.from(board);
    final current = next[index];
    next[index] = current.copyWith(
      rotationQuarters: (current.rotationQuarters + delta) % 4,
    );
    return next;
  }

  /// Returns true only when every tile is in its [correctIndex] and upright (rotation == 0).
  static bool isSolved(List<PuzzleTile> board) {
    for (var i = 0; i < board.length; i++) {
      if (board[i].correctIndex != i || board[i].rotationQuarters != 0) {
        return false;
      }
    }
    return true;
  }

  /// Validates that [board] has exactly [gridSize * gridSize] unique tiles and no duplicates.
  static bool validateBoard(List<PuzzleTile> board, int gridSize) {
    final expected = gridSize * gridSize;
    if (board.length != expected) return false;
    final seenIds = <int>{};
    for (final tile in board) {
      if (tile.id < 0 || tile.id >= expected) return false;
      if (!seenIds.add(tile.id)) return false;
    }
    return seenIds.length == expected;
  }

  /// Exact minimum number of pairwise swaps to sort [board] using cycle decomposition:
  /// minSwaps = N - numberOfCycles.
  static int computeMinimumSwaps(List<PuzzleTile> board) {
    final n = board.length;
    final visited = List<bool>.filled(n, false);
    var cycles = 0;
    for (var i = 0; i < n; i++) {
      if (visited[i]) continue;
      cycles++;
      var j = i;
      while (!visited[j]) {
        visited[j] = true;
        j = board[j].correctIndex;
      }
    }
    return n - cycles;
  }

  /// Finds a beneficial swap (indexA, indexB) that places at least one tile
  /// into its correct position. Returns null if already solved.
  static SwapMove? findBestSwapHint(List<PuzzleTile> board) {
    for (var i = 0; i < board.length; i++) {
      if (board[i].correctIndex != i) {
        final target = board[i].correctIndex;
        return SwapMove(indexA: i, indexB: target);
      }
    }
    return null;
  }

  /// Calculates score, 1-3 stars, and coins earned.
  static PuzzleResult calculateResult({
    required DifficultyLevel difficulty,
    required GameMode mode,
    required int elapsedSeconds,
    required int swapsUsed,
    required int minimumSwaps,
    required int hintsUsed,
  }) {
    final baseScore = difficulty.tileCount * 100;
    final efficiencyRatio =
        swapsUsed <= 0 ? 1.0 : (minimumSwaps / swapsUsed).clamp(0.2, 1.0);
    final timeBonus = (difficulty.tileCount * 15 - elapsedSeconds).clamp(0, 500);
    final hintPenalty = hintsUsed * 50;
    final modeMultiplier = switch (mode) {
      GameMode.timeChallenge => 1.25,
      GameMode.limitedSwaps => 1.25,
      GameMode.rotationChallenge => 1.3,
      GameMode.dailyChallenge => 1.2,
      _ => 1.0,
    };

    final rawScore =
        ((baseScore * efficiencyRatio) + timeBonus - hintPenalty) * modeMultiplier;
    final score = rawScore.round().clamp(50, 99999);

    final isPerfect = swapsUsed <= minimumSwaps && hintsUsed == 0;
    int stars = 1;
    if (efficiencyRatio >= 0.85 && hintsUsed == 0) {
      stars = 3;
    } else if (efficiencyRatio >= 0.6) {
      stars = 2;
    }

    final coinsEarned = (stars * 10) +
        (difficulty.gridSize * 3) +
        (isPerfect ? 15 : 0) +
        (mode == GameMode.dailyChallenge ? 25 : 0);

    return PuzzleResult(
      score: score,
      stars: stars,
      coinsEarned: coinsEarned,
      elapsedSeconds: elapsedSeconds,
      swapsUsed: swapsUsed,
      minimumSwaps: minimumSwaps,
      difficulty: difficulty,
      mode: mode,
      isPerfect: isPerfect,
    );
  }
}
