import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.profile,
    required this.savedGame,
    required this.onPlayNow,
    required this.onResumeGame,
    required this.onRandomGallery,
    required this.onDailyChallenge,
    required this.onMultiplayer,
    required this.onOpenGallery,
    required this.onOpenProfile,
    required this.onOpenSettings,
    required this.onShowHowToPlay,
    required this.onShowPrivacy,
  });

  final PlayerProfile profile;
  final SavedGameState? savedGame;
  final VoidCallback onPlayNow;
  final VoidCallback onResumeGame;
  final VoidCallback onRandomGallery;
  final VoidCallback onDailyChallenge;
  final VoidCallback onMultiplayer;
  final VoidCallback onOpenGallery;
  final VoidCallback onOpenProfile;
  final VoidCallback onOpenSettings;
  final VoidCallback onShowHowToPlay;
  final VoidCallback onShowPrivacy;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.monetization_on,
                            color: AppTheme.goldAccent, size: 18),
                        label: Text('${profile.coins}'),
                      ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: onOpenProfile,
                            icon: const Icon(Icons.person_rounded),
                            tooltip: 'Profile',
                          ),
                          IconButton(
                            onPressed: onOpenSettings,
                            icon: const Icon(Icons.settings_rounded),
                            tooltip: 'Settings',
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [AppTheme.primaryPurple, AppTheme.electricBlue],
                        ),
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryPurple.withValues(alpha: 0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.grid_view_rounded,
                        size: 64,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'PuzzleMe',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your Pictures. Your Puzzle. Your Challenge.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.electricBlue,
                        ),
                  ),
                  const SizedBox(height: 32),
                  if (savedGame != null) ...[
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successGreen,
                        foregroundColor: Colors.black,
                      ),
                      onPressed: onResumeGame,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(
                        'Resume ${savedGame!.difficulty.label} (${savedGame!.mode.label})',
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ElevatedButton.icon(
                    onPressed: onPlayNow,
                    icon: const Icon(Icons.sports_esports_rounded),
                    label: const Text('Play Now'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onRandomGallery,
                    icon: const Icon(Icons.shuffle_rounded),
                    label: const Text('Random Gallery Mode'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onDailyChallenge,
                    icon: const Icon(Icons.today_rounded),
                    label: const Text('Daily Challenge'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onMultiplayer,
                    icon: const Icon(Icons.groups_rounded),
                    label: const Text('Multiplayer (4P Video & Voice)'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: onOpenGallery,
                    icon: const Icon(Icons.photo_library_rounded),
                    label: const Text('My Authorised Photos'),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: onShowHowToPlay,
                        child: const Text('How to Play'),
                      ),
                      const Text('•'),
                      TextButton(
                        onPressed: onShowPrivacy,
                        child: const Text('Privacy Policy'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
