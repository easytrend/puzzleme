import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../engine/puzzle_engine.dart';
import '../models/puzzle_models.dart';
import '../services/multiplayer_service.dart';
import '../services/sound_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/puzzle_tile_widget.dart';

class GameplayScreen extends StatefulWidget {
  const GameplayScreen({
    super.key,
    required this.image,
    required this.imageId,
    required this.imagePath,
    required this.isProcedural,
    required this.difficulty,
    required this.mode,
    required this.profile,
    required this.soundService,
    required this.storageService,
    this.initialState,
    this.multiplayerService,
    this.localVideoRenderer,
    this.localStream,
    this.showMultiplayerOverlays = false,
    this.onStopMultiplayerMedia,
    required this.onCoinsChanged,
    required this.onCompleted,
  });

  final ui.Image image;
  final String imageId;
  final String imagePath;
  final bool isProcedural;
  final DifficultyLevel difficulty;
  final GameMode mode;
  final PlayerProfile profile;
  final SoundService soundService;
  final StorageService storageService;
  final SavedGameState? initialState;
  final MultiplayerService? multiplayerService;
  final RTCVideoRenderer? localVideoRenderer;
  final MediaStream? localStream;
  final bool showMultiplayerOverlays;
  final VoidCallback? onStopMultiplayerMedia;
  final ValueChanged<int> onCoinsChanged;
  final void Function(PuzzleResult result, ui.Image image) onCompleted;

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen> {
  static const int hintCost = 15;
  static const int previewCost = 10;

  late List<PuzzleTile> _board;
  late int _minimumSwaps;
  late int _coins;
  int _swapsUsed = 0;
  int _elapsedSeconds = 0;
  int _hintsUsed = 0;
  int? _selectedIndex;
  SwapMove? _hintMove;
  bool _showPreview = false;
  bool _paused = false;
  bool _cameraOn = true;
  bool _micOn = true;
  Offset? _cameraOffset;

  int get _progressPercent {
    if (_board.isEmpty) return 0;
    var correct = 0;
    for (var i = 0; i < _board.length; i++) {
      if (_board[i].correctIndex == i && _board[i].rotationQuarters == 0) {
        correct++;
      }
    }
    return ((correct / _board.length) * 100).round();
  }

  final List<SwapMove> _undoStack = [];
  final List<SwapMove> _redoStack = [];
  final List<String> _tileActivities = [];
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _coins = widget.profile.coins;
    if (widget.initialState != null) {
      _board = List.of(widget.initialState!.board);
      _swapsUsed = widget.initialState!.swapsUsed;
      _minimumSwaps = widget.initialState!.minimumSwaps;
      _elapsedSeconds = widget.initialState!.elapsedSeconds;
      _hintsUsed = widget.initialState!.hintsUsed;
    } else {
      _board = PuzzleEngine.generateBoard(
        gridSize: widget.difficulty.gridSize,
        enableRotations: widget.mode == GameMode.rotationChallenge,
        seed: widget.mode == GameMode.dailyChallenge
            ? DateTime.now().year * 10000 +
                DateTime.now().month * 100 +
                DateTime.now().day
            : null,
      );
      _minimumSwaps = PuzzleEngine.computeMinimumSwaps(_board);
    }
    _startTimer();
    widget.multiplayerService?.gameStopped.addListener(_onRemoteStop);
    widget.multiplayerService?.peersVersion.addListener(_onRemoteUpdate);
    widget.multiplayerService?.remoteActivity.addListener(_onRemoteUpdate);
  }

  void _onRemoteUpdate() {
    if (mounted) setState(() {});
  }

  void _onRemoteStop() {
    if (widget.multiplayerService?.gameStopped.value == true && mounted) {
      _timer?.cancel();
      Navigator.of(context).pop();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_paused && mounted) {
        setState(() => _elapsedSeconds++);
        if (widget.mode == GameMode.timeChallenge &&
            widget.difficulty.optionalTimeLimitSeconds != null &&
            _elapsedSeconds >= widget.difficulty.optionalTimeLimitSeconds!) {
          _timer?.cancel();
          _showGameOverDialog('Time is up!');
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.multiplayerService?.gameStopped.removeListener(_onRemoteStop);
    widget.multiplayerService?.peersVersion.removeListener(_onRemoteUpdate);
    widget.multiplayerService?.remoteActivity.removeListener(_onRemoteUpdate);
    widget.onStopMultiplayerMedia?.call();
    super.dispose();
  }

  void _toggleCamera() {
    final next = !_cameraOn;
    for (final t in widget.localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = next;
    }
    setState(() => _cameraOn = next);
  }

  void _toggleMic() {
    final next = !_micOn;
    for (final t in widget.localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) {
      t.enabled = next;
    }
    setState(() => _micOn = next);
  }

  Future<void> _stopGame() async {
    _timer?.cancel();
    await widget.multiplayerService?.sendStopGame();
    widget.onStopMultiplayerMedia?.call();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _persistState() async {
    await widget.storageService.saveGame(
      SavedGameState(
        imageId: widget.imageId,
        imagePath: widget.imagePath,
        isProcedural: widget.isProcedural,
        difficulty: widget.difficulty,
        mode: widget.mode,
        board: _board,
        swapsUsed: _swapsUsed,
        minimumSwaps: _minimumSwaps,
        elapsedSeconds: _elapsedSeconds,
        hintsUsed: _hintsUsed,
      ),
    );
  }

  void _onTileTap(int index) {
    if (_paused || _showPreview) return;
    if (_selectedIndex == null) {
      widget.soundService.playSelect();
      setState(() => _selectedIndex = index);
      return;
    }
    if (_selectedIndex == index) {
      setState(() => _selectedIndex = null);
      return;
    }
    _performSwap(_selectedIndex!, index);
  }

  void _performSwap(int indexA, int indexB) {
    widget.soundService.playSwap();
    setState(() {
      _board = PuzzleEngine.swapTiles(_board, indexA, indexB);
      _swapsUsed++;
      _selectedIndex = null;
      _hintMove = null;
      _undoStack.add(SwapMove(indexA: indexA, indexB: indexB));
      _redoStack.clear();
      _tileActivities.insert(0, 'Swapped #${indexA + 1} ↔ #${indexB + 1}');
      if (_tileActivities.length > 3) _tileActivities.removeLast();
    });
    _persistState();
    widget.multiplayerService?.sendProgress(
      _progressPercent,
      'Opponent swapped #${indexA + 1} ↔ #${indexB + 1}',
    );
    _checkCompletionOrLimit();
  }

  void _onTileDoubleTap(int index) {
    if (widget.mode != GameMode.rotationChallenge || _paused) return;
    widget.soundService.playSwap();
    setState(() {
      _board = PuzzleEngine.rotateTile(_board, index);
      _swapsUsed++;
      _undoStack.add(SwapMove(indexA: index, indexB: index, isRotation: true));
      _redoStack.clear();
      _tileActivities.insert(0, 'Rotated #${index + 1} 90°');
      if (_tileActivities.length > 3) _tileActivities.removeLast();
    });
    _persistState();
    widget.multiplayerService?.sendProgress(
      _progressPercent,
      'Opponent rotated #${index + 1} 90°',
    );
    _checkCompletionOrLimit();
  }

  void _checkCompletionOrLimit() {
    if (PuzzleEngine.isSolved(_board)) {
      _timer?.cancel();
      widget.storageService.clearSavedGame();
      widget.soundService.playWin();
      final result = PuzzleEngine.calculateResult(
        difficulty: widget.difficulty,
        mode: widget.mode,
        elapsedSeconds: _elapsedSeconds,
        swapsUsed: _swapsUsed,
        minimumSwaps: _minimumSwaps,
        hintsUsed: _hintsUsed,
      );
      widget.onCompleted(result, widget.image);
      return;
    }

    if (widget.mode == GameMode.limitedSwaps &&
        widget.difficulty.optionalSwapLimit != null &&
        _swapsUsed >= widget.difficulty.optionalSwapLimit!) {
      _timer?.cancel();
      _showGameOverDialog('Out of swaps!');
    }
  }

  void _undo() {
    if (_undoStack.isEmpty) return;
    final move = _undoStack.removeLast();
    setState(() {
      _board = move.isRotation
          ? PuzzleEngine.rotateTile(_board, move.indexA, delta: 3)
          : PuzzleEngine.swapTiles(_board, move.indexA, move.indexB);
      _redoStack.add(move);
    });
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    final move = _redoStack.removeLast();
    setState(() {
      _board = move.isRotation
          ? PuzzleEngine.rotateTile(_board, move.indexA, delta: 1)
          : PuzzleEngine.swapTiles(_board, move.indexA, move.indexB);
      _undoStack.add(move);
    });
  }

  bool _spendCoins(int cost, String featureName) {
    if (_coins < cost) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Need $cost coins for $featureName (you have $_coins).'),
        ),
      );
      return false;
    }
    setState(() => _coins -= cost);
    widget.onCoinsChanged(_coins);
    return true;
  }

  void _useHint() {
    final hint = PuzzleEngine.findBestSwapHint(_board);
    if (hint == null) return;
    if (!_spendCoins(hintCost, 'Hint')) return;
    setState(() {
      _hintMove = hint;
      _hintsUsed++;
    });
  }

  void _togglePreview() {
    if (_showPreview) {
      setState(() => _showPreview = false);
      return;
    }
    if (!_spendCoins(previewCost, 'Preview')) return;
    setState(() => _showPreview = true);
  }

  void _restart() {
    setState(() {
      _board = PuzzleEngine.generateBoard(
        gridSize: widget.difficulty.gridSize,
        enableRotations: widget.mode == GameMode.rotationChallenge,
      );
      _minimumSwaps = PuzzleEngine.computeMinimumSwaps(_board);
      _swapsUsed = 0;
      _elapsedSeconds = 0;
      _hintsUsed = 0;
      _selectedIndex = null;
      _hintMove = null;
      _undoStack.clear();
      _redoStack.clear();
    });
  }

  void _showGameOverDialog(String reason) {
    widget.multiplayerService?.sendStopGame();
    widget.onStopMultiplayerMedia?.call();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Challenge Ended'),
        content: Text(reason),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text('Home'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _restart();
              _startTimer();
            },
            child: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gridSize = widget.difficulty.gridSize;
    final timeDisplay = '${(_elapsedSeconds ~/ 60).toString().padLeft(2, '0')}:'
        '${(_elapsedSeconds % 60).toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.difficulty.label} • ${widget.mode.label}'),
        actions: [
          IconButton(
            icon: Icon(_paused ? Icons.play_arrow : Icons.pause),
            onPressed: () => setState(() => _paused = !_paused),
            tooltip: _paused ? 'Resume' : 'Pause',
          ),
          IconButton(
            icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
            onPressed: _stopGame,
            tooltip: 'Stop Game',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatChip(icon: Icons.timer_outlined, label: timeDisplay),
                  _StatChip(icon: Icons.swap_horiz, label: 'Swaps: $_swapsUsed'),
                  _StatChip(
                    icon: Icons.monetization_on,
                    label: '$_coins',
                    color: AppTheme.goldAccent,
                  ),
                ],
              ),
            ),
            if (widget.mode == GameMode.rotationChallenge)
              const Padding(
                padding: EdgeInsets.only(bottom: 4),
                child: Text(
                  'Double-tap a tile to rotate 90°',
                  style: TextStyle(fontSize: 12, color: AppTheme.electricBlue),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final imgAspect = widget.image.width / widget.image.height;
                  final maxW = constraints.maxWidth - 8;
                  final maxH = constraints.maxHeight - 8;
                  double boardW = maxW;
                  double boardH = boardW / imgAspect;
                  if (boardH > maxH) {
                    boardH = maxH;
                    boardW = boardH * imgAspect;
                  }
                  final camPos = _cameraOffset ?? Offset(constraints.maxWidth - 120, 8);

                  return Stack(
                    children: [
                      Center(
                        child: SizedBox(
                          width: boardW,
                          height: boardH,
                          child: _paused
                              ? const Center(
                                  child: Text(
                                    'PAUSED',
                                    style: TextStyle(
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                )
                              : _showPreview
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: RawImage(
                                        image: widget.image,
                                        fit: BoxFit.contain,
                                      ),
                                    )
                                  : GridView.builder(
                                      physics: const NeverScrollableScrollPhysics(),
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: gridSize,
                                        crossAxisSpacing: 2,
                                        mainAxisSpacing: 2,
                                        childAspectRatio: imgAspect,
                                      ),
                                      itemCount: _board.length,
                                      itemBuilder: (context, index) {
                                        final tile = _board[index];
                                        final isHinted = _hintMove != null &&
                                            (_hintMove!.indexA == index ||
                                                _hintMove!.indexB == index);
                                        return DragTarget<int>(
                                          onAcceptWithDetails: (details) {
                                            _performSwap(details.data, index);
                                          },
                                          builder: (context, candidateData, _) {
                                            return Draggable<int>(
                                              data: index,
                                              feedback: SizedBox(
                                                width: 72,
                                                height: 72,
                                                child: Opacity(
                                                  opacity: 0.85,
                                                  child: PuzzleTileWidget(
                                                    image: widget.image,
                                                    tile: tile,
                                                    gridSize: gridSize,
                                                    isSelected: true,
                                                    isHinted: false,
                                                    onTap: () {},
                                                  ),
                                                ),
                                              ),
                                              childWhenDragging: Opacity(
                                                opacity: 0.35,
                                                child: PuzzleTileWidget(
                                                  image: widget.image,
                                                  tile: tile,
                                                  gridSize: gridSize,
                                                  isSelected: false,
                                                  isHinted: false,
                                                  onTap: () {},
                                                ),
                                              ),
                                              child: PuzzleTileWidget(
                                                image: widget.image,
                                                tile: tile,
                                                gridSize: gridSize,
                                                isSelected: _selectedIndex == index ||
                                                    candidateData.isNotEmpty,
                                                isHinted: isHinted,
                                                onTap: () => _onTileTap(index),
                                                onDoubleTap: () =>
                                                    _onTileDoubleTap(index),
                                              ),
                                            );
                                          },
                                        );
                                      },
                                    ),
                        ),
                      ),
                      if (widget.showMultiplayerOverlays && _tileActivities.isNotEmpty)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: _tileActivities
                                  .map(
                                    (a) => Text(
                                      a,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ),
                      if (widget.showMultiplayerOverlays)
                        Positioned(
                          left: camPos.dx.clamp(0.0, (constraints.maxWidth - 116).clamp(0.0, 9999.0)),
                          top: camPos.dy.clamp(0.0, (constraints.maxHeight - 116).clamp(0.0, 9999.0)),
                          child: GestureDetector(
                            onPanUpdate: (details) {
                              setState(() {
                                _cameraOffset = Offset(
                                  (camPos.dx + details.delta.dx)
                                      .clamp(0.0, (constraints.maxWidth - 116).clamp(0.0, 9999.0)),
                                  (camPos.dy + details.delta.dy)
                                      .clamp(0.0, (constraints.maxHeight - 116).clamp(0.0, 9999.0)),
                                );
                              });
                            },
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Container(
                                  width: 112,
                                  height: 84,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: Colors.black87,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppTheme.electricBlue,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (widget.multiplayerService?.hasRemotePeers == true)
                                        Row(
                                          children: widget.multiplayerService!.remotePeers
                                              .take(3)
                                              .map(
                                                (p) => Expanded(
                                                  child: Stack(
                                                    fit: StackFit.expand,
                                                    children: [
                                                      RTCVideoView(
                                                        p.renderer,
                                                        objectFit: RTCVideoViewObjectFit
                                                            .RTCVideoViewObjectFitCover,
                                                      ),
                                                      Positioned(
                                                        top: 4,
                                                        left: 4,
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 5,
                                                            vertical: 2,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: Colors.black
                                                                .withValues(alpha: 0.75),
                                                            borderRadius:
                                                                BorderRadius.circular(6),
                                                          ),
                                                          child: Text(
                                                            '${p.progress}%',
                                                            style: const TextStyle(
                                                              color: AppTheme.successGreen,
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                        )
                                      else if (_cameraOn && widget.localVideoRenderer != null)
                                        RTCVideoView(
                                          widget.localVideoRenderer!,
                                          mirror: true,
                                          objectFit: RTCVideoViewObjectFit
                                              .RTCVideoViewObjectFitCover,
                                        )
                                      else
                                        const Center(
                                          child: Icon(
                                            Icons.videocam_off,
                                            color: Colors.white54,
                                            size: 26,
                                          ),
                                        ),
                                      if (widget.multiplayerService?.hasRemotePeers != true)
                                        Positioned(
                                          top: 4,
                                          left: 4,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.75),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              '$_progressPercent%',
                                              style: const TextStyle(
                                                color: AppTheme.successGreen,
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    InkWell(
                                      onTap: _toggleMic,
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: Colors.black54,
                                        child: Icon(
                                          _micOn ? Icons.mic : Icons.mic_off,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    InkWell(
                                      onTap: _toggleCamera,
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: Colors.black54,
                                        child: Icon(
                                          _cameraOn ? Icons.videocam : Icons.videocam_off,
                                          size: 15,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  IconButton(
                    onPressed: _undoStack.isEmpty ? null : _undo,
                    icon: const Icon(Icons.undo),
                    tooltip: 'Undo',
                  ),
                  IconButton(
                    onPressed: _redoStack.isEmpty ? null : _redo,
                    icon: const Icon(Icons.redo),
                    tooltip: 'Redo',
                  ),
                  IconButton(
                    onPressed: _useHint,
                    icon: const Icon(Icons.lightbulb_outline),
                    tooltip: 'Hint ($hintCost coins)',
                  ),
                  IconButton(
                    onPressed: _togglePreview,
                    icon: Icon(
                      _showPreview ? Icons.grid_on : Icons.visibility_outlined,
                    ),
                    tooltip: _showPreview
                        ? 'Hide Preview'
                        : 'Preview Original ($previewCost coins)',
                  ),
                  IconButton(
                    onPressed: _restart,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Restart',
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    this.color,
  });

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 18, color: color ?? AppTheme.electricBlue),
      label: Text(label),
    );
  }
}
