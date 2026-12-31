import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.achievements,
    this.onSignInTap,
  });

  final PlayerProfile profile;
  final List<Achievement> achievements;
  final VoidCallback? onSignInTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Player Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: AppTheme.primaryPurple,
                    child: Icon(Icons.person, size: 32, color: Colors.white),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.displayName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text('Level ${profile.level} • ${profile.coins} Coins'),
                      ],
                    ),
                  ),
                  if (onSignInTap != null)
                    TextButton(
                      onPressed: onSignInTap,
                      child: const Text('Account'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _StatRow('Completed Puzzles', '${profile.totalCompleted}'),
                  _StatRow('Total Swaps', '${profile.totalSwaps}'),
                  _StatRow(
                    'Best Time',
                    profile.bestTimeSeconds != null
                        ? '${profile.bestTimeSeconds}s'
                        : '—',
                  ),
                  _StatRow('Daily Streak', '${profile.dailyStreak} days'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Achievements',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          ...achievements.map(
            (a) => Card(
              child: ListTile(
                leading: Icon(
                  a.unlocked ? Icons.emoji_events : Icons.lock_outline,
                  color: a.unlocked ? AppTheme.goldAccent : Colors.grey,
                ),
                title: Text(a.title),
                subtitle: Text(a.description),
                trailing: Text('+${a.rewardCoins}'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.label, this.value);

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
