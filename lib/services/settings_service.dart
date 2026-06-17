import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../screens/screen_shared.dart';

class PlaybackSettings {
  PlaybackSettings({
    this.autoResume = true,
    this.rememberVolume = true,
    this.rememberBrightness = false,
    this.defaultSpeed = 1.0,
    this.keyboardShortcuts = true,
    this.hardwareAcceleration = true,
    this.volume = 75.0,
    this.brightness = 0.8,
    this.themeMode = AppThemeMode.system,
  });

  bool autoResume;
  bool rememberVolume;
  bool rememberBrightness;
  double defaultSpeed;
  bool keyboardShortcuts;
  bool hardwareAcceleration;
  double volume;
  double brightness;
  AppThemeMode themeMode;

  factory PlaybackSettings.fromJson(Map<String, dynamic> json) {
    AppThemeMode parseTheme(String? val) {
      if (val == null) return AppThemeMode.system;
      return AppThemeMode.values.firstWhere(
        (e) => e.toString() == val,
        orElse: () => AppThemeMode.system,
      );
    }

    return PlaybackSettings(
      autoResume: json['autoResume'] ?? true,
      rememberVolume: json['rememberVolume'] ?? true,
      rememberBrightness: json['rememberBrightness'] ?? false,
      defaultSpeed: (json['defaultSpeed'] as num?)?.toDouble() ?? 1.0,
      keyboardShortcuts: json['keyboardShortcuts'] ?? true,
      hardwareAcceleration: json['hardwareAcceleration'] ?? true,
      volume: (json['volume'] as num?)?.toDouble() ?? 75.0,
      brightness: (json['brightness'] as num?)?.toDouble() ?? 0.8,
      themeMode: parseTheme(json['themeMode']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'autoResume': autoResume,
      'rememberVolume': rememberVolume,
      'rememberBrightness': rememberBrightness,
      'defaultSpeed': defaultSpeed,
      'keyboardShortcuts': keyboardShortcuts,
      'hardwareAcceleration': hardwareAcceleration,
      'volume': volume,
      'brightness': brightness,
      'themeMode': themeMode.toString(),
    };
  }

  PlaybackSettings copyWith({
    bool? autoResume,
    bool? rememberVolume,
    bool? rememberBrightness,
    double? defaultSpeed,
    bool? keyboardShortcuts,
    bool? hardwareAcceleration,
    double? volume,
    double? brightness,
    AppThemeMode? themeMode,
  }) {
    return PlaybackSettings(
      autoResume: autoResume ?? this.autoResume,
      rememberVolume: rememberVolume ?? this.rememberVolume,
      rememberBrightness: rememberBrightness ?? this.rememberBrightness,
      defaultSpeed: defaultSpeed ?? this.defaultSpeed,
      keyboardShortcuts: keyboardShortcuts ?? this.keyboardShortcuts,
      hardwareAcceleration: hardwareAcceleration ?? this.hardwareAcceleration,
      volume: volume ?? this.volume,
      brightness: brightness ?? this.brightness,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class SettingsService {
  PlaybackSettings _settings = PlaybackSettings();

  PlaybackSettings get settings => _settings;

  Future<File> get _settingsFile async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/settings.json');
  }

  Future<PlaybackSettings> loadSettings() async {
    try {
      final file = await _settingsFile;
      if (file.existsSync()) {
        final content = await file.readAsString();
        final json = jsonDecode(content) as Map<String, dynamic>;
        _settings = PlaybackSettings.fromJson(json);
      }
    } catch (_) {
      // Return defaults if parsing fails
    }
    return _settings;
  }

  Future<void> saveSettings(PlaybackSettings settings) async {
    _settings = settings;
    try {
      final file = await _settingsFile;
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }
      await file.writeAsString(jsonEncode(_settings.toJson()));
    } catch (_) {
      // Ignore write errors
    }
  }
}
