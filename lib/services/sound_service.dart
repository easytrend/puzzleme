import 'package:flutter/services.dart';
import '../models/puzzle_models.dart';

class SoundService {
  AppSettings _settings = const AppSettings();

  void updateSettings(AppSettings settings) {
    _settings = settings;
  }

  Future<void> playSelect() async {
    if (_settings.vibrationEnabled) {
      await HapticFeedback.selectionClick();
    }
    if (_settings.soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> playSwap() async {
    if (_settings.vibrationEnabled) {
      await HapticFeedback.lightImpact();
    }
    if (_settings.soundEnabled) {
      await SystemSound.play(SystemSoundType.click);
    }
  }

  Future<void> playWin() async {
    if (_settings.vibrationEnabled) {
      await HapticFeedback.heavyImpact();
    }
    if (_settings.soundEnabled) {
      await SystemSound.play(SystemSoundType.alert);
    }
  }
}
