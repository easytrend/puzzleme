import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models/puzzle_models.dart';
import 'services/multiplayer_service.dart';
import 'screens/auth_screen.dart';
import 'screens/completion_screen.dart';
import 'screens/gallery_screen.dart';
import 'screens/gameplay_screen.dart';
import 'screens/multiplayer_lobby_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/gallery_service.dart';
import 'services/sound_service.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (MultiplayerService.isConfigured) {
    final url = const String.fromEnvironment('SUPABASE_URL')
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
    final key = const String.fromEnvironment('SUPABASE_ANON_KEY').trim();
    await Supabase.initialize(
      url: url,
      anonKey: key,
    );
  }
  runApp(const PicSwapApp());
}

class PicSwapApp extends StatefulWidget {
  const PicSwapApp({super.key});

  @override
  State<PicSwapApp> createState() => _PicSwapAppState();
}

class _PicSwapAppState extends State<PicSwapApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final StorageService _storage = StorageService();
  final GalleryService _gallery = GalleryService();
  final SoundService _sound = SoundService();

  bool _loaded = false;
  PlayerProfile _profile = const PlayerProfile();
  AppSettings _settings = const AppSettings();
  List<AuthorisedImage> _images = [];
  List<Achievement> _achievements = [];
  SavedGameState? _savedGame;

  String? _pendingJoinRoomCode;

  @override
  void initState() {
    super.initState();
    final segments = Uri.base.pathSegments;
    if (segments.length >= 2 && segments[0] == 'join') {
      _pendingJoinRoomCode = segments[1];
    }
    _init();
  }

  Future<void> _init() async {
    _profile = await _storage.loadProfile();
    _settings = await _storage.loadSettings();
    _images = await _storage.loadAuthorisedImages();
    _achievements = await _storage.loadAchievements();
    _savedGame = await _storage.loadSavedGame();
    _sound.updateSettings(_settings);
    if (mounted) {
      setState(() => _loaded = true);
      if (_pendingJoinRoomCode != null) {
        final code = _pendingJoinRoomCode!;
        _pendingJoinRoomCode = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final navCtx = _navigatorKey.currentContext;
          if (mounted && navCtx != null) {
            _openMultiplayer(navCtx, initialRoomCode: code);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'PuzzleMe',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      themeMode: _settings.darkMode ? ThemeMode.dark : ThemeMode.light,
      home: !_loaded
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : !_settings.onboardingCompleted
              ? OnboardingScreen(
                  onComplete: () async {
                    final next = _settings.copyWith(onboardingCompleted: true);
                    await _storage.saveSettings(next);
                    setState(() => _settings = next);
                  },
                )
              : Builder(
                  builder: (ctx) => WelcomeScreen(
                    profile: _profile,
                    savedGame: _savedGame,
                    onPlayNow: () => _showPlaySetup(ctx),
                    onResumeGame: () => _resumeSavedGame(ctx),
                    onRandomGallery: () => _startRandomGallery(ctx),
                    onDailyChallenge: () => _startDailyChallenge(ctx),
                    onMultiplayer: () => _openMultiplayer(ctx),
                    onOpenGallery: () => _openGallery(ctx),
                    onOpenProfile: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ProfileScreen(
                          profile: _profile,
                          achievements: _achievements,
                          onSignInTap: () => Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (authCtx) => AuthScreen(
                                onAuthenticated: (username) async {
                                  final updated = _profile.copyWith(displayName: username);
                                  await _storage.saveProfile(updated);
                                  if (mounted) setState(() => _profile = updated);
                                  if (authCtx.mounted) Navigator.of(authCtx).pop();
                                },
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    onOpenSettings: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SettingsScreen(
                          settings: _settings,
                          onChanged: (next) async {
                            await _storage.saveSettings(next);
                            _sound.updateSettings(next);
                            setState(() => _settings = next);
                          },
                        ),
                      ),
                    ),
                    onShowHowToPlay: () => Navigator.of(ctx).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OnboardingScreen(
                          onComplete: () => Navigator.of(ctx).pop(),
                        ),
                      ),
                    ),
                    onShowPrivacy: () => _showPrivacyDialog(ctx),
                  ),
                ),
    );
  }

  Future<void> _showPlaySetup(BuildContext context) async {
    var diff = _settings.defaultDifficulty;
    var mode = _settings.defaultMode;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Choose Difficulty & Mode',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<DifficultyLevel>(
                value: diff,
                decoration: const InputDecoration(labelText: 'Difficulty'),
                items: DifficultyLevel.values
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text('${d.label} (${d.gridSize}x${d.gridSize})'),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModal(() => diff = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<GameMode>(
                value: mode,
                decoration: const InputDecoration(labelText: 'Game Mode'),
                items: GameMode.values
                    .map(
                      (m) => DropdownMenuItem(value: m, child: Text(m.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModal(() => mode = v);
                },
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _launchPuzzle(context, difficulty: diff, mode: mode);
                },
                child: const Text('Start Puzzle'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _startRandomGallery(BuildContext context) async {
    final lastId = await _storage.loadLastRandomImageId();
    final picked = _gallery.pickRandomImage(_images, lastImageId: lastId);
    if (picked != null) {
      await _storage.saveLastRandomImageId(picked.id);
    }
    if (!context.mounted) return;
    await _launchPuzzle(
      context,
      difficulty: _settings.defaultDifficulty,
      mode: GameMode.randomGallery,
      selectedImage: picked,
    );
  }

  Future<void> _startDailyChallenge(BuildContext context) async {
    await _launchPuzzle(
      context,
      difficulty: DifficultyLevel.medium,
      mode: GameMode.dailyChallenge,
    );
  }

  Future<void> _resumeSavedGame(BuildContext context) async {
    final saved = _savedGame;
    if (saved == null) return;
    final uiImage = saved.isProcedural
        ? await _gallery.generateProceduralArtwork(seed: saved.imageId.hashCode)
        : await _gallery.loadSquareUiImage(saved.imagePath);
    if (uiImage == null) {
      await _storage.clearSavedGame();
      setState(() => _savedGame = null);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Saved photo is no longer accessible. Please pick another.'),
          ),
        );
      }
      return;
    }
    if (!context.mounted) return;
    _pushGameplay(
      context,
      image: uiImage,
      imageId: saved.imageId,
      imagePath: saved.imagePath,
      isProcedural: saved.isProcedural,
      difficulty: saved.difficulty,
      mode: saved.mode,
      initialState: saved,
    );
  }

  Future<void> _launchPuzzle(
    BuildContext context, {
    required DifficultyLevel difficulty,
    required GameMode mode,
    AuthorisedImage? selectedImage,
    bool showMultiplayerOverlays = false,
    MultiplayerService? multiplayerService,
    RTCVideoRenderer? localVideoRenderer,
    MediaStream? localStream,
    VoidCallback? onStopMultiplayerMedia,
  }) async {
    var candidate = selectedImage ??
        (_images.isNotEmpty ? _gallery.pickRandomImage(_images) : null);

    if (candidate == null) {
      final picked = await _gallery.pickSingleImage();
      if (picked == null) return;
      candidate = picked;
      final nextImages = List<AuthorisedImage>.from(_images)..add(picked);
      await _storage.saveAuthorisedImages(nextImages);
      if (mounted) setState(() => _images = nextImages);
    }

    final uiImage = await _gallery.loadSquareUiImage(
      candidate.path,
      bytesBase64: candidate.bytesBase64,
    );
    if (uiImage == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not load the selected image.')),
        );
      }
      return;
    }

    if (!context.mounted) return;
    _pushGameplay(
      context,
      image: uiImage,
      imageId: candidate.id,
      imagePath: candidate.path,
      isProcedural: false,
      difficulty: difficulty,
      mode: mode,
      showMultiplayerOverlays: showMultiplayerOverlays,
      multiplayerService: multiplayerService,
      localVideoRenderer: localVideoRenderer,
      localStream: localStream,
      onStopMultiplayerMedia: onStopMultiplayerMedia,
    );
  }

  void _pushGameplay(
    BuildContext context, {
    required ui.Image image,
    required String imageId,
    required String imagePath,
    required bool isProcedural,
    required DifficultyLevel difficulty,
    required GameMode mode,
    SavedGameState? initialState,
    bool showMultiplayerOverlays = false,
    MultiplayerService? multiplayerService,
    RTCVideoRenderer? localVideoRenderer,
    MediaStream? localStream,
    VoidCallback? onStopMultiplayerMedia,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (gameCtx) => GameplayScreen(
          image: image,
          imageId: imageId,
          imagePath: imagePath,
          isProcedural: isProcedural,
          difficulty: difficulty,
          mode: mode,
          profile: _profile,
          soundService: _sound,
          storageService: _storage,
          initialState: initialState,
          showMultiplayerOverlays: showMultiplayerOverlays,
          multiplayerService: multiplayerService,
          localVideoRenderer: localVideoRenderer,
          localStream: localStream,
          onStopMultiplayerMedia: onStopMultiplayerMedia,
          onCoinsChanged: (newCoins) async {
            final updated = _profile.copyWith(coins: newCoins);
            await _storage.saveProfile(updated);
            if (mounted) setState(() => _profile = updated);
          },
          onCompleted: (result, solvedImage) async {
            await _handleCompletion(result, imageId);
            if (!gameCtx.mounted) return;
            Navigator.of(gameCtx).pushReplacement(
              MaterialPageRoute<void>(
                builder: (compCtx) => CompletionScreen(
                  result: result,
                  image: solvedImage,
                  onNextRandom: () {
                    Navigator.of(compCtx).pop();
                    _startRandomGallery(context);
                  },
                  onPlayAgain: () {
                    Navigator.of(compCtx).pop();
                    _launchPuzzle(context, difficulty: difficulty, mode: mode);
                  },
                  onIncreaseDifficulty: difficulty.index < DifficultyLevel.values.length - 1
                      ? () {
                          Navigator.of(compCtx).pop();
                          _launchPuzzle(
                            context,
                            difficulty: DifficultyLevel.values[difficulty.index + 1],
                            mode: mode,
                          );
                        }
                      : null,
                  onReturnHome: () => Navigator.of(compCtx).pop(),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _handleCompletion(PuzzleResult result, String imageId) async {
    final completedIds = Set<String>.from(_profile.completedImageIds)..add(imageId);
    final bestTime = _profile.bestTimeSeconds == null
        ? result.elapsedSeconds
        : (result.elapsedSeconds < _profile.bestTimeSeconds!
            ? result.elapsedSeconds
            : _profile.bestTimeSeconds);

    var nextProfile = _profile.copyWith(
      coins: _profile.coins + result.coinsEarned,
      totalCompleted: _profile.totalCompleted + 1,
      totalSwaps: _profile.totalSwaps + result.swapsUsed,
      bestTimeSeconds: bestTime,
      completedImageIds: completedIds.toList(),
    );

    final nextAchievements = _achievements.map((a) {
      if (a.unlocked) return a;
      final shouldUnlock = switch (a.id) {
        'first_win' => nextProfile.totalCompleted >= 1,
        'puzzle_master' => nextProfile.totalCompleted >= 100,
        'speed_solver' => result.elapsedSeconds <= 30,
        'perfect_solver' => result.isPerfect,
        'photo_explorer' => nextProfile.completedImageIds.length >= 20,
        _ => false,
      };
      if (shouldUnlock) {
        nextProfile = nextProfile.copyWith(coins: nextProfile.coins + a.rewardCoins);
        return a.copyWith(unlocked: true, unlockedAtIso: DateTime.now().toIso8601String());
      }
      return a;
    }).toList();

    await _storage.saveProfile(nextProfile);
    await _storage.saveAchievements(nextAchievements);
    setState(() {
      _profile = nextProfile;
      _achievements = nextAchievements;
      _savedGame = null;
    });
  }

  void _openMultiplayer(BuildContext context, {String? initialRoomCode}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (mpCtx) => MultiplayerLobbyScreen(
          playerName: _profile.displayName,
          galleryService: _gallery,
          initialRoomCode: initialRoomCode,
          onStartSharedPuzzle: (payload) {
            Navigator.of(mpCtx).pop();
            _launchPuzzle(
              context,
              difficulty: _settings.defaultDifficulty,
              mode: GameMode.classic,
              selectedImage: payload.image,
              showMultiplayerOverlays: true,
              multiplayerService: payload.service,
              localVideoRenderer: payload.renderer,
              localStream: payload.stream,
              onStopMultiplayerMedia: payload.stopMedia,
            );
          },
        ),
      ),
    );
  }

  void _openGallery(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (galCtx) => GalleryScreen(
          images: _images,
          galleryService: _gallery,
          onImagesChanged: (next) async {
            await _storage.saveAuthorisedImages(next);
            setState(() => _images = next);
          },
          onSelectImageForPlay: (img) {
            Navigator.of(galCtx).pop();
            _launchPuzzle(
              context,
              difficulty: _settings.defaultDifficulty,
              mode: GameMode.classic,
              selectedImage: img,
            );
          },
        ),
      ),
    );
  }

  void _showPrivacyDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Privacy Policy'),
        content: const Text(
          'PicSwap Puzzle processes your authorised photos locally on your device. '
          'No personal photos are ever uploaded, shared, or sent to analytics or ad networks.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
