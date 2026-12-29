import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/puzzle_models.dart';

class SavedGameState {
  const SavedGameState({
    required this.imageId,
    required this.imagePath,
    required this.isProcedural,
    required this.difficulty,
    required this.mode,
    required this.board,
    required this.swapsUsed,
    required this.minimumSwaps,
    required this.elapsedSeconds,
    required this.hintsUsed,
  });

  final String imageId;
  final String imagePath;
  final bool isProcedural;
  final DifficultyLevel difficulty;
  final GameMode mode;
  final List<PuzzleTile> board;
  final int swapsUsed;
  final int minimumSwaps;
  final int elapsedSeconds;
  final int hintsUsed;

  Map<String, dynamic> toJson() => {
        'imageId': imageId,
        'imagePath': imagePath,
        'isProcedural': isProcedural,
        'difficulty': difficulty.name,
        'mode': mode.name,
        'board': board.map((t) => t.toJson()).toList(),
        'swapsUsed': swapsUsed,
        'minimumSwaps': minimumSwaps,
        'elapsedSeconds': elapsedSeconds,
        'hintsUsed': hintsUsed,
      };

  factory SavedGameState.fromJson(Map<String, dynamic> json) => SavedGameState(
        imageId: json['imageId'] as String,
        imagePath: json['imagePath'] as String,
        isProcedural: json['isProcedural'] as bool? ?? false,
        difficulty: DifficultyLevel.values.firstWhere(
          (d) => d.name == json['difficulty'],
          orElse: () => DifficultyLevel.easy,
        ),
        mode: GameMode.values.firstWhere(
          (m) => m.name == json['mode'],
          orElse: () => GameMode.classic,
        ),
        board: (json['board'] as List<dynamic>)
            .map((e) => PuzzleTile.fromJson(e as Map<String, dynamic>))
            .toList(),
        swapsUsed: json['swapsUsed'] as int,
        minimumSwaps: json['minimumSwaps'] as int,
        elapsedSeconds: json['elapsedSeconds'] as int,
        hintsUsed: json['hintsUsed'] as int,
      );
}

class StorageService {
  static const _profileKey = 'picswap_profile_v1';
  static const _settingsKey = 'picswap_settings_v1';
  static const _imagesKey = 'picswap_authorised_images_v1';
  static const _achievementsKey = 'picswap_achievements_v1';
  static const _savedGameKey = 'picswap_saved_game_v1';
  static const _lastRandomImageKey = 'picswap_last_random_image_v1';

  Future<PlayerProfile> loadProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null) return const PlayerProfile();
    try {
      return PlayerProfile.decode(raw);
    } catch (_) {
      return const PlayerProfile();
    }
  }

  Future<void> saveProfile(PlayerProfile profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, profile.encode());
  }

  Future<AppSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return const AppSettings();
    try {
      return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  Future<List<AuthorisedImage>> loadAuthorisedImages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_imagesKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AuthorisedImage.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveAuthorisedImages(List<AuthorisedImage> images) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _imagesKey,
      jsonEncode(images.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<Achievement>> loadAchievements() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_achievementsKey);
    if (raw == null) return defaultAchievements();
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Achievement.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return defaultAchievements();
    }
  }

  Future<void> saveAchievements(List<Achievement> achievements) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _achievementsKey,
      jsonEncode(achievements.map((e) => e.toJson()).toList()),
    );
  }

  Future<SavedGameState?> loadSavedGame() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedGameKey);
    if (raw == null) return null;
    try {
      return SavedGameState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveGame(SavedGameState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedGameKey, jsonEncode(state.toJson()));
  }

  Future<void> clearSavedGame() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedGameKey);
  }

  Future<String?> loadLastRandomImageId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_lastRandomImageKey);
  }

  Future<void> saveLastRandomImageId(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastRandomImageKey, id);
  }

  static List<Achievement> defaultAchievements() => const [
        Achievement(
          id: 'first_win',
          title: 'First Win',
          description: 'Complete your first puzzle.',
          rewardCoins: 25,
        ),
        Achievement(
          id: 'puzzle_master',
          title: 'Puzzle Master',
          description: 'Complete 100 puzzles.',
          rewardCoins: 250,
        ),
        Achievement(
          id: 'speed_solver',
          title: 'Speed Solver',
          description: 'Complete a puzzle in under 30 seconds.',
          rewardCoins: 50,
        ),
        Achievement(
          id: 'perfect_solver',
          title: 'Perfect Solver',
          description: 'Finish using the minimum possible number of swaps.',
          rewardCoins: 75,
        ),
        Achievement(
          id: 'photo_explorer',
          title: 'Photo Explorer',
          description: 'Complete puzzles from 20 different authorised pictures.',
          rewardCoins: 100,
        ),
        Achievement(
          id: 'daily_champion',
          title: 'Daily Champion',
          description: 'Complete daily challenges for 7 days in a row.',
          rewardCoins: 150,
        ),
      ];
}
