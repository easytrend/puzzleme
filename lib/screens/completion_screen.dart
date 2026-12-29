import 'dart:ui' as ui;
import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';
import '../theme/app_theme.dart';

class CompletionScreen extends StatefulWidget {
  const CompletionScreen({
    super.key,
    required this.result,
    required this.image,
    required this.onNextRandom,
    required this.onPlayAgain,
    required this.onIncreaseDifficulty,
    required this.onReturnHome,
  });

  final PuzzleResult result;
  final ui.Image image;
  final VoidCallback onNextRandom;
  final VoidCallback onPlayAgain;
  final VoidCallback? onIncreaseDifficulty;
  final VoidCallback onReturnHome;

  @override
  State<CompletionScreen> createState() => _CompletionScreenState();
}

class _CompletionScreenState extends State<CompletionScreen> {
  late final ConfettiController _confetti;

  @override
  void initState() {
    super.initState();
    _confetti = ConfettiController(duration: const Duration(seconds: 3))..play();
  }

  @override
  void dispose() {
    _confetti.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text(
                        'Puzzle Completed!',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          3,
                          (i) => Icon(
                            i < r.stars ? Icons.star_rounded : Icons.star_border_rounded,
                            color: AppTheme.goldAccent,
                            size: 44,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          width: 200,
                          height: 200,
                          child: RawImage(image: widget.image, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              _RowStat('Score', '${r.score}'),
                              _RowStat('Time', '${r.elapsedSeconds}s'),
                              _RowStat(
                                'Swaps',
                                '${r.swapsUsed} (min ${r.minimumSwaps})',
                              ),
                              _RowStat('Coins Earned', '+${r.coinsEarned}'),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: widget.onNextRandom,
                          icon: const Icon(Icons.shuffle),
                          label: const Text('Next Random Picture'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (widget.onIncreaseDifficulty != null) ...[
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: widget.onIncreaseDifficulty,
                            icon: const Icon(Icons.trending_up),
                            label: const Text('Increase Difficulty'),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: widget.onPlayAgain,
                              child: const Text('Play Again'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextButton(
                              onPressed: widget.onReturnHome,
                              child: const Text('Return Home'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            ConfettiWidget(
              confettiController: _confetti,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _RowStat extends StatelessWidget {
  const _RowStat(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
