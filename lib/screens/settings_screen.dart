import 'package:flutter/material.dart';

import 'screen_shared.dart';
import 'screen_widgets.dart';
import '../services/settings_service.dart';

/// Desktop settings interface for appearance, playback, library, and storage.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onNavigate,
    required this.settings,
    required this.onSettingsChanged,
    required this.scanService,
    this.favoriteCount = 0,
    this.recentlyPlayedCount = 0,
    this.watchLaterCount = 0,
    this.onClearHistory,
  });

  final ValueChanged<int> onNavigate;
  final PlaybackSettings settings;
  final ValueChanged<PlaybackSettings> onSettingsChanged;
  final LocalVideoScanService scanService;
  final int favoriteCount;
  final int recentlyPlayedCount;
  final int watchLaterCount;
  final VoidCallback? onClearHistory;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isScanning = false;
  int _totalVideoCount = 0;

  @override
  void initState() {
    super.initState();
    _loadVideoCount();
  }

  Future<void> _loadVideoCount() async {
    final result = await widget.scanService.getAllVideos(offset: 0, limit: 1);
    if (mounted) {
      setState(() => _totalVideoCount = result.totalCount);
    }
  }

  Future<void> _scanLibrary() async {
    setState(() => _isScanning = true);
    await widget.scanService.scanDefaultLocations();
    if (mounted) {
      await _loadVideoCount();
      if (mounted) {
        setState(() => _isScanning = false);
        showAppSnackBar(context, 'Library scan completed');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DesktopShell(
      selectedIndex: 4,
      onNavigate: widget.onNavigate,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Settings',
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Customize your video player experience',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 32),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 900;

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            _AppearanceSection(
                              themeMode: widget.settings.themeMode,
                              onThemeModeChanged: (mode) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(themeMode: mode),
                                );
                              },
                            ),
                            const SizedBox(height: 20),
                            _PlaybackSection(
                              autoResume: widget.settings.autoResume,
                              rememberVolume: widget.settings.rememberVolume,
                              rememberBrightness: widget.settings.rememberBrightness,
                              defaultSpeed: widget.settings.defaultSpeed,
                              keyboardShortcuts: widget.settings.keyboardShortcuts,
                              hardwareAcceleration: widget.settings.hardwareAcceleration,
                              onAutoResumeChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(autoResume: v),
                                );
                              },
                              onRememberVolumeChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(rememberVolume: v),
                                );
                              },
                              onRememberBrightnessChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(rememberBrightness: v),
                                );
                              },
                              onDefaultSpeedChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(defaultSpeed: v),
                                );
                              },
                              onKeyboardShortcutsChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(keyboardShortcuts: v),
                                );
                              },
                              onHardwareAccelerationChanged: (v) {
                                widget.onSettingsChanged(
                                  widget.settings.copyWith(hardwareAcceleration: v),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          children: [
                            _LibrarySection(
                              isScanning: _isScanning,
                              onScanLibrary: _scanLibrary,
                              totalVideos: _totalVideoCount,
                              favoriteCount: widget.favoriteCount,
                              recentlyPlayedCount: widget.recentlyPlayedCount,
                              watchLaterCount: widget.watchLaterCount,
                              onClearHistory: widget.onClearHistory,
                            ),
                            const SizedBox(height: 20),
                            const _AboutSection(),
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    _AppearanceSection(
                      themeMode: widget.settings.themeMode,
                      onThemeModeChanged: (mode) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(themeMode: mode),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    _PlaybackSection(
                      autoResume: widget.settings.autoResume,
                      rememberVolume: widget.settings.rememberVolume,
                      rememberBrightness: widget.settings.rememberBrightness,
                      defaultSpeed: widget.settings.defaultSpeed,
                      keyboardShortcuts: widget.settings.keyboardShortcuts,
                      hardwareAcceleration: widget.settings.hardwareAcceleration,
                      onAutoResumeChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(autoResume: v),
                        );
                      },
                      onRememberVolumeChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(rememberVolume: v),
                        );
                      },
                      onRememberBrightnessChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(rememberBrightness: v),
                        );
                      },
                      onDefaultSpeedChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(defaultSpeed: v),
                        );
                      },
                      onKeyboardShortcutsChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(keyboardShortcuts: v),
                        );
                      },
                      onHardwareAccelerationChanged: (v) {
                        widget.onSettingsChanged(
                          widget.settings.copyWith(hardwareAcceleration: v),
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    _LibrarySection(
                      isScanning: _isScanning,
                      onScanLibrary: _scanLibrary,
                      totalVideos: _totalVideoCount,
                      favoriteCount: widget.favoriteCount,
                      recentlyPlayedCount: widget.recentlyPlayedCount,
                      watchLaterCount: widget.watchLaterCount,
                      onClearHistory: widget.onClearHistory,
                    ),
                    const SizedBox(height: 20),
                    const _AboutSection(),
                  ],
                );
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection({
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final AppThemeMode themeMode;
  final ValueChanged<AppThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'Appearance',
      icon: Icons.palette_outlined,
      child: Column(
        children: AppThemeMode.values.map((mode) {
          return _ThemeOptionTile(
            mode: mode,
            groupValue: themeMode,
            onTap: () => onThemeModeChanged(mode),
          );
        }).toList(),
      ),
    );
  }
}

class _ThemeOptionTile extends StatefulWidget {
  const _ThemeOptionTile({
    required this.mode,
    required this.groupValue,
    required this.onTap,
  });

  final AppThemeMode mode;
  final AppThemeMode groupValue;
  final VoidCallback onTap;

  @override
  State<_ThemeOptionTile> createState() => _ThemeOptionTileState();
}

class _ThemeOptionTileState extends State<_ThemeOptionTile> {
  bool _hovered = false;

  IconData get _icon {
    switch (widget.mode) {
      case AppThemeMode.system:
        return Icons.brightness_auto_outlined;
      case AppThemeMode.light:
        return Icons.light_mode_outlined;
      case AppThemeMode.dark:
        return Icons.dark_mode_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = widget.mode == widget.groupValue;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: selected
              ? kPrimaryColor.withValues(alpha: 0.1)
              : _hovered
                  ? theme.colorScheme.onSurface.withValues(alpha: 0.04)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? kPrimaryColor.withValues(alpha: 0.4)
                : theme.dividerColor.withValues(alpha: 0.3),
          ),
        ),
        child: ListTile(
          onTap: widget.onTap,
          leading: Radio<AppThemeMode>(
            value: widget.mode,
            groupValue: widget.groupValue,
            onChanged: (_) => widget.onTap(),
            activeColor: kPrimaryColor,
          ),
          title: Row(
            children: [
              Icon(_icon, size: 20, color: selected ? kPrimaryColor : null),
              const SizedBox(width: 12),
              Text(widget.mode.label),
            ],
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

class _PlaybackSection extends StatelessWidget {
  const _PlaybackSection({
    required this.autoResume,
    required this.rememberVolume,
    required this.rememberBrightness,
    required this.defaultSpeed,
    required this.keyboardShortcuts,
    required this.hardwareAcceleration,
    required this.onAutoResumeChanged,
    required this.onRememberVolumeChanged,
    required this.onRememberBrightnessChanged,
    required this.onDefaultSpeedChanged,
    required this.onKeyboardShortcutsChanged,
    required this.onHardwareAccelerationChanged,
  });

  final bool autoResume;
  final bool rememberVolume;
  final bool rememberBrightness;
  final double defaultSpeed;
  final bool keyboardShortcuts;
  final bool hardwareAcceleration;
  final ValueChanged<bool> onAutoResumeChanged;
  final ValueChanged<bool> onRememberVolumeChanged;
  final ValueChanged<bool> onRememberBrightnessChanged;
  final ValueChanged<double> onDefaultSpeedChanged;
  final ValueChanged<bool> onKeyboardShortcutsChanged;
  final ValueChanged<bool> onHardwareAccelerationChanged;

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'Playback Settings',
      icon: Icons.play_circle_outline,
      child: Column(
        children: [
          _SettingsSwitch(
            title: 'Auto Resume Playback',
            value: autoResume,
            onChanged: onAutoResumeChanged,
          ),
          _SettingsSwitch(
            title: 'Remember Volume',
            value: rememberVolume,
            onChanged: onRememberVolumeChanged,
          ),
          _SettingsSwitch(
            title: 'Remember Brightness',
            value: rememberBrightness,
            onChanged: onRememberBrightnessChanged,
          ),
          _SettingsSlider(
            title: 'Default Playback Speed',
            value: defaultSpeed,
            min: 0.5,
            max: 2.0,
            divisions: 6,
            label: '${defaultSpeed}x',
            onChanged: onDefaultSpeedChanged,
          ),
          _SettingsSwitch(
            title: 'Enable Keyboard Shortcuts',
            value: keyboardShortcuts,
            onChanged: onKeyboardShortcutsChanged,
          ),
          _SettingsSwitch(
            title: 'Enable Hardware Acceleration',
            value: hardwareAcceleration,
            onChanged: onHardwareAccelerationChanged,
          ),
        ],
      ),
    );
  }
}

class _LibrarySection extends StatelessWidget {
  const _LibrarySection({
    required this.isScanning,
    required this.onScanLibrary,
    this.totalVideos = 0,
    this.favoriteCount = 0,
    this.recentlyPlayedCount = 0,
    this.watchLaterCount = 0,
    this.onClearHistory,
  });

  final bool isScanning;
  final VoidCallback onScanLibrary;
  final int totalVideos;
  final int favoriteCount;
  final int recentlyPlayedCount;
  final int watchLaterCount;
  final VoidCallback? onClearHistory;

  @override
  Widget build(BuildContext context) {
    return _SettingsSection(
      title: 'Library Settings',
      icon: Icons.video_library_outlined,
      child: Column(
        children: [
          _SettingsStatRow(
            label: 'Total Videos',
            value: '$totalVideos',
          ),
          _SettingsStatRow(
            label: 'Favorite Videos',
            value: '$favoriteCount',
          ),
          _SettingsStatRow(
            label: 'History Videos',
            value: '$recentlyPlayedCount',
          ),
          _SettingsStatRow(
            label: 'Watch Later Videos',
            value: '$watchLaterCount',
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: isScanning ? null : onScanLibrary,
                icon: isScanning
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync),
                label: Text(isScanning ? 'Scanning...' : 'Scan Library Again'),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  onClearHistory?.call();
                  showAppSnackBar(context, 'Playback history cleared');
                },
                icon: const Icon(Icons.history),
                label: const Text('Clear History'),
              ),
              OutlinedButton.icon(
                onPressed: () => showAppSnackBar(context, 'Cache cleared'),
                icon: const Icon(Icons.cleaning_services_outlined),
                label: const Text('Clear Cache'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}


class _AboutSection extends StatelessWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return _SettingsSection(
      title: 'About',
      icon: Icons.info_outline,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: kPrimaryColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.play_circle_filled,
                  color: kPrimaryColor,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Video Player Desktop',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Application Name',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SettingsStatRow(label: 'Version', value: '1.0.0'),
          _SettingsStatRow(label: 'Build Number', value: '2026.06.16'),
          const SizedBox(height: 12),
          Text(
            'License Information',
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'This application is licensed under the MIT License. '
            'See LICENSE file for full details.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DesktopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: kPrimaryColor, size: 22),
              const SizedBox(width: 10),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

class _SettingsSwitch extends StatelessWidget {
  const _SettingsSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      activeColor: kPrimaryColor,
      contentPadding: EdgeInsets.zero,
    );
  }
}

class _SettingsSlider extends StatelessWidget {
  const _SettingsSlider({
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title),
            Text(label, style: TextStyle(color: kPrimaryColor, fontWeight: FontWeight.w600)),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
          activeColor: kPrimaryColor,
        ),
      ],
    );
  }
}

class _SettingsStatRow extends StatelessWidget {
  const _SettingsStatRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
