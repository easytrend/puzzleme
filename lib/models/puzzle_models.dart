import 'dart:convert';

enum DifficultyLevel {
  beginner(2, 'Beginner', 0, null, null),
  easy(3, 'Easy', 0, null, null),
  medium(4, 'Medium', 1, 32, null),
  hard(5, 'Hard', 3, 55, null),
  expert(6, 'Expert', 6, null, 240),
  master(7, 'Master', 10, 110, 360),
  legend(8, 'Legend', 15, 160, 480);

  const DifficultyLevel(
    this.gridSize,
    this.label,
    this.unlockWinsRequired,
    this.optionalSwapLimit,
    this.optionalTimeLimitSeconds,
  );

  final int gridSize;
  final String label;
  final int unlockWinsRequired;
  final int? optionalSwapLimit;
  final int? optionalTimeLimitSeconds;

  int get tileCount => gridSize * gridSize;
}

enum GameMode {
  classic('Classic', 'Unlimited time and swaps. Relaxing gameplay.'),
  timeChallenge('Time Challenge', 'Beat the countdown for time-based bonuses.'),
  limitedSwaps('Limited Swaps', 'Solve within a strict move budget.'),
  randomGallery('Random Gallery', 'Play random photos from your authorised collection.'),
  dailyChallenge('Daily Challenge', 'One new seeded challenge every day.'),
  relax('Relax Mode', 'No limits, gentle pace, zero pressure.'),
  rotationChallenge('Rotation Challenge', 'Fix both tile positions and 90-degree rotations.');

  const GameMode(this.label, this.description);
  final String label;
  final String description;
}

class PuzzleTile {
  const PuzzleTile({
    required this.id,
    required this.correctIndex,
    this.rotationQuarters = 0,
  });

  /// Unique tile identifier (0 .. gridSize^2 - 1).
  final int id;

  /// The target board slot index where this tile belongs.
  final int correctIndex;

  /// Rotation in 90-degree clockwise steps: 0, 1 (90), 2 (180), 3 (270).
  final int rotationQuarters;

  PuzzleTile copyWith({int? rotationQuarters}) {
    return PuzzleTile(
      id: id,
      correctIndex: correctIndex,
      rotationQuarters: (rotationQuarters ?? this.rotationQuarters) % 4,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'correctIndex': correctIndex,
        'rotationQuarters': rotationQuarters,
      };

  factory PuzzleTile.fromJson(Map<String, dynamic> json) => PuzzleTile(
        id: json['id'] as int,
        correctIndex: json['correctIndex'] as int,
        rotationQuarters: json['rotationQuarters'] as int? ?? 0,
      );
}

class SwapMove {
  const SwapMove({
    required this.indexA,
    required this.indexB,
    this.isRotation = false,
  });

  final int indexA;
  final int indexB;
  final bool isRotation;

  Map<String, dynamic> toJson() => {
        'indexA': indexA,
        'indexB': indexB,
        'isRotation': isRotation,
      };

  factory SwapMove.fromJson(Map<String, dynamic> json) => SwapMove(
        indexA: json['indexA'] as int,
        indexB: json['indexB'] as int,
        isRotation: json['isRotation'] as bool? ?? false,
      );
}

class PuzzleResult {
  const PuzzleResult({
    required this.score,
    required this.stars,
    required this.coinsEarned,
    required this.elapsedSeconds,
    required this.swapsUsed,
    required this.minimumSwaps,
    required this.difficulty,
    required this.mode,
    required this.isPerfect,
  });

  final int score;
  final int stars;
  final int coinsEarned;
  final int elapsedSeconds;
  final int swapsUsed;
  final int minimumSwaps;
  final DifficultyLevel difficulty;
  final GameMode mode;
  final bool isPerfect;
}

class AuthorisedImage {
  const AuthorisedImage({
    required this.id,
    required this.path,
    required this.name,
    required this.addedAtIso,
    this.isBundled = false,
    this.bytesBase64,
  });

  final String id;
  final String path;
  final String name;
  final String addedAtIso;
  final bool isBundled;
  final String? bytesBase64;

  Map<String, dynamic> toJson() => {
        'id': id,
        'path': path,
        'name': name,
        'addedAtIso': addedAtIso,
        'isBundled': isBundled,
        'bytesBase64': bytesBase64,
      };

  factory AuthorisedImage.fromJson(Map<String, dynamic> json) => AuthorisedImage(
        id: json['id'] as String,
        path: json['path'] as String,
        name: json['name'] as String,
        addedAtIso: json['addedAtIso'] as String,
        isBundled: json['isBundled'] as bool? ?? false,
        bytesBase64: json['bytesBase64'] as String?,
      );
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.rewardCoins,
    this.unlocked = false,
    this.unlockedAtIso,
  });

  final String id;
  final String title;
  final String description;
  final int rewardCoins;
  final bool unlocked;
  final String? unlockedAtIso;

  Achievement copyWith({bool? unlocked, String? unlockedAtIso}) => Achievement(
        id: id,
        title: title,
        description: description,
        rewardCoins: rewardCoins,
        unlocked: unlocked ?? this.unlocked,
        unlockedAtIso: unlockedAtIso ?? this.unlockedAtIso,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'rewardCoins': rewardCoins,
        'unlocked': unlocked,
        'unlockedAtIso': unlockedAtIso,
      };

  factory Achievement.fromJson(Map<String, dynamic> json) => Achievement(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        rewardCoins: json['rewardCoins'] as int,
        unlocked: json['unlocked'] as bool? ?? false,
        unlockedAtIso: json['unlockedAtIso'] as String?,
      );
}

class PlayerProfile {
  const PlayerProfile({
    this.displayName = 'Player',
    this.coins = 100,
    this.totalCompleted = 0,
    this.totalSwaps = 0,
    this.bestTimeSeconds,
    this.dailyStreak = 0,
    this.lastDailyDate,
    this.completedImageIds = const [],
  });

  final String displayName;
  final int coins;
  final int totalCompleted;
  final int totalSwaps;
  final int? bestTimeSeconds;
  final int dailyStreak;
  final String? lastDailyDate;
  final List<String> completedImageIds;

  int get level => (totalCompleted ~/ 5) + 1;

  PlayerProfile copyWith({
    String? displayName,
    int? coins,
    int? totalCompleted,
    int? totalSwaps,
    int? bestTimeSeconds,
    int? dailyStreak,
    String? lastDailyDate,
    List<String>? completedImageIds,
  }) {
    return PlayerProfile(
      displayName: displayName ?? this.displayName,
      coins: coins ?? this.coins,
      totalCompleted: totalCompleted ?? this.totalCompleted,
      totalSwaps: totalSwaps ?? this.totalSwaps,
      bestTimeSeconds: bestTimeSeconds ?? this.bestTimeSeconds,
      dailyStreak: dailyStreak ?? this.dailyStreak,
      lastDailyDate: lastDailyDate ?? this.lastDailyDate,
      completedImageIds: completedImageIds ?? this.completedImageIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'displayName': displayName,
        'coins': coins,
        'totalCompleted': totalCompleted,
        'totalSwaps': totalSwaps,
        'bestTimeSeconds': bestTimeSeconds,
        'dailyStreak': dailyStreak,
        'lastDailyDate': lastDailyDate,
        'completedImageIds': completedImageIds,
      };

  factory PlayerProfile.fromJson(Map<String, dynamic> json) => PlayerProfile(
        displayName: json['displayName'] as String? ?? 'Player',
        coins: json['coins'] as int? ?? 100,
        totalCompleted: json['totalCompleted'] as int? ?? 0,
        totalSwaps: json['totalSwaps'] as int? ?? 0,
        bestTimeSeconds: json['bestTimeSeconds'] as int?,
        dailyStreak: json['dailyStreak'] as int? ?? 0,
        lastDailyDate: json['lastDailyDate'] as String?,
        completedImageIds: (json['completedImageIds'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            const [],
      );

  String encode() => jsonEncode(toJson());
  factory PlayerProfile.decode(String raw) =>
      PlayerProfile.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

class AppSettings {
  const AppSettings({
    this.soundEnabled = true,
    this.musicEnabled = false,
    this.vibrationEnabled = true,
    this.reducedMotion = false,
    this.darkMode = true,
    this.randomModeEnabled = true,
    this.defaultDifficulty = DifficultyLevel.hard,
    this.defaultMode = GameMode.classic,
    this.onboardingCompleted = false,
  });

  final bool soundEnabled;
  final bool musicEnabled;
  final bool vibrationEnabled;
  final bool reducedMotion;
  final bool darkMode;
  final bool randomModeEnabled;
  final DifficultyLevel defaultDifficulty;
  final GameMode defaultMode;
  final bool onboardingCompleted;

  AppSettings copyWith({
    bool? soundEnabled,
    bool? musicEnabled,
    bool? vibrationEnabled,
    bool? reducedMotion,
    bool? darkMode,
    bool? randomModeEnabled,
    DifficultyLevel? defaultDifficulty,
    GameMode? defaultMode,
    bool? onboardingCompleted,
  }) {
    return AppSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      musicEnabled: musicEnabled ?? this.musicEnabled,
      vibrationEnabled: vibrationEnabled ?? this.vibrationEnabled,
      reducedMotion: reducedMotion ?? this.reducedMotion,
      darkMode: darkMode ?? this.darkMode,
      randomModeEnabled: randomModeEnabled ?? this.randomModeEnabled,
      defaultDifficulty: defaultDifficulty ?? this.defaultDifficulty,
      defaultMode: defaultMode ?? this.defaultMode,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'soundEnabled': soundEnabled,
        'musicEnabled': musicEnabled,
        'vibrationEnabled': vibrationEnabled,
        'reducedMotion': reducedMotion,
        'darkMode': darkMode,
        'randomModeEnabled': randomModeEnabled,
        'defaultDifficulty': defaultDifficulty.name,
        'defaultMode': defaultMode.name,
        'onboardingCompleted': onboardingCompleted,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        soundEnabled: json['soundEnabled'] as bool? ?? true,
        musicEnabled: json['musicEnabled'] as bool? ?? false,
        vibrationEnabled: json['vibrationEnabled'] as bool? ?? true,
        reducedMotion: json['reducedMotion'] as bool? ?? false,
        darkMode: json['darkMode'] as bool? ?? true,
        randomModeEnabled: json['randomModeEnabled'] as bool? ?? true,
        defaultDifficulty: DifficultyLevel.values.firstWhere(
          (d) => d.name == json['defaultDifficulty'],
          orElse: () => DifficultyLevel.hard,
        ),
        defaultMode: GameMode.values.firstWhere(
          (m) => m.name == json['defaultMode'],
          orElse: () => GameMode.classic,
        ),
        onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      );
}
