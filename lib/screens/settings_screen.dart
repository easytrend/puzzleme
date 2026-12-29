import 'package:flutter/material.dart';
import '../models/puzzle_models.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings;
  }

  void _update(AppSettings next) {
    setState(() => _settings = next);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          SwitchListTile(
            title: const Text('Sound Effects'),
            value: _settings.soundEnabled,
            onChanged: (v) => _update(_settings.copyWith(soundEnabled: v)),
          ),
          SwitchListTile(
            title: const Text('Vibration / Haptics'),
            value: _settings.vibrationEnabled,
            onChanged: (v) => _update(_settings.copyWith(vibrationEnabled: v)),
          ),
          SwitchListTile(
            title: const Text('Dark Mode'),
            value: _settings.darkMode,
            onChanged: (v) => _update(_settings.copyWith(darkMode: v)),
          ),
          SwitchListTile(
            title: const Text('Reduced Motion'),
            value: _settings.reducedMotion,
            onChanged: (v) => _update(_settings.copyWith(reducedMotion: v)),
          ),
          SwitchListTile(
            title: const Text('Random Gallery Mode'),
            value: _settings.randomModeEnabled,
            onChanged: (v) => _update(_settings.copyWith(randomModeEnabled: v)),
          ),
          ListTile(
            title: const Text('Default Difficulty'),
            trailing: DropdownButton<DifficultyLevel>(
              value: _settings.defaultDifficulty,
              onChanged: (v) {
                if (v != null) _update(_settings.copyWith(defaultDifficulty: v));
              },
              items: DifficultyLevel.values
                  .map(
                    (d) => DropdownMenuItem(
                      value: d,
                      child: Text('${d.label} (${d.gridSize}x${d.gridSize})'),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
