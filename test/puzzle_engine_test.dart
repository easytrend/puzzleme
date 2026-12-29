import 'package:flutter_test/flutter_test.dart';
import 'package:picswap_puzzle/engine/puzzle_engine.dart';
import 'package:picswap_puzzle/models/puzzle_models.dart';

void main() {
  group('PuzzleEngine', () {
    test('Critical swap test: swaps any two occupied positions without duplicates or blanks', () {
      for (final level in DifficultyLevel.values) {
        final board = PuzzleEngine.generateBoard(gridSize: level.gridSize, seed: 42);
        expect(board.length, level.tileCount);
        expect(PuzzleEngine.validateBoard(board, level.gridSize), isTrue);
        expect(PuzzleEngine.isSolved(board), isFalse);

        // Swap non-adjacent tiles: first and last
        final first = board.first;
        final last = board.last;
        final swapped = PuzzleEngine.swapTiles(board, 0, board.length - 1);

        expect(swapped.first.id, last.id);
        expect(swapped.last.id, first.id);
        expect(PuzzleEngine.validateBoard(swapped, level.gridSize), isTrue);
      }
    });

    test('Minimum swaps cycle decomposition solves board', () {
      var board = PuzzleEngine.generateBoard(gridSize: 4, seed: 123);
      final minSwaps = PuzzleEngine.computeMinimumSwaps(board);
      var steps = 0;
      while (!PuzzleEngine.isSolved(board)) {
        final hint = PuzzleEngine.findBestSwapHint(board);
        expect(hint, isNotNull);
        board = PuzzleEngine.swapTiles(board, hint!.indexA, hint.indexB);
        steps++;
      }
      expect(steps, minSwaps);
    });

    test('Rotation Challenge rotates tile 90 degrees and detects win only when upright', () {
      var board = List.generate(
        4,
        (i) => PuzzleTile(id: i, correctIndex: i, rotationQuarters: i == 0 ? 3 : 0),
      );
      expect(PuzzleEngine.isSolved(board), isFalse);
      board = PuzzleEngine.rotateTile(board, 0);
      expect(PuzzleEngine.isSolved(board), isTrue);
    });
  });
}
