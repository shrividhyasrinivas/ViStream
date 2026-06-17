import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'screens/favorites_screen.dart';
import 'screens/home_screen.dart';
import 'screens/player_screen.dart';
import 'screens/recentlyplayed_screen.dart';
import 'screens/screen_shared.dart';
import 'screens/settings_screen.dart';
import 'screens/watchlater_screen.dart';
import 'services/real_scan_service.dart';
import 'services/settings_service.dart';
import 'services/playback_service.dart';
import 'services/thumbnail_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const VideoPlayerApp());
}

class VideoPlayerApp extends StatefulWidget {
  const VideoPlayerApp({super.key});

  @override
  State<VideoPlayerApp> createState() => _VideoPlayerAppState();
}

class _VideoPlayerAppState extends State<VideoPlayerApp> {
  AppThemeMode _themeMode = AppThemeMode.system;
  int _currentIndex = 0;
  int _lastNonPlayerIndex = 0;
  bool _pipActive = false;
  late final RealLocalVideoScanService _scanService;
  late final SettingsService _settingsService;
  late final PlaybackPositionService _playbackService;
  PlaybackSettings _settings = PlaybackSettings();
  VideoItem? _selectedVideo;

  Player? _player;
  VideoController? _videoController;
  StreamSubscription<bool>? _playerPlayingSubscription;
  bool _forceResume = false;

  // ---------------------------------------------------------------------------
  // Central State: Favorites, Watch Later, Recently Played
  // ---------------------------------------------------------------------------
  final List<VideoItem> _favorites = [];
  final List<VideoItem> _watchLater = [];
  final List<VideoItem> _recentlyPlayed = [];

  @override
  void initState() {
    super.initState();
    _scanService = RealLocalVideoScanService();
    _settingsService = SettingsService();
    _playbackService = PlaybackPositionService();
    _loadPersistedData();
  }

  Future<void> _loadPersistedData() async {
    final settings = await _settingsService.loadSettings();
    final history = await _playbackService.loadHistory();
    if (mounted) {
      setState(() {
        _settings = settings;
        _themeMode = settings.themeMode;
        _recentlyPlayed.clear();
        _recentlyPlayed.addAll(history);
      });
    }
  }

  @override
  void dispose() {
    _scanService.dispose();
    _playerPlayingSubscription?.cancel();
    _player?.dispose();
    ThumbnailService.isPlaybackActive = false;
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Favorites
  // ---------------------------------------------------------------------------
  bool _isFavorite(VideoItem video) =>
      _favorites.any((v) => v.id == video.id);

  void _addToFavorites(VideoItem video) {
    if (!_isFavorite(video)) {
      setState(() => _favorites.insert(0, video));
    }
  }

  void _removeFromFavorites(VideoItem video) {
    setState(() => _favorites.removeWhere((v) => v.id == video.id));
  }

  void _toggleFavorite(VideoItem video) {
    if (_isFavorite(video)) {
      _removeFromFavorites(video);
    } else {
      _addToFavorites(video);
    }
  }

  // ---------------------------------------------------------------------------
  // Watch Later
  // ---------------------------------------------------------------------------
  bool _isWatchLater(VideoItem video) =>
      _watchLater.any((v) => v.id == video.id);

  void _addToWatchLater(VideoItem video) {
    if (!_isWatchLater(video)) {
      setState(() => _watchLater.insert(
            0,
            VideoItem(
              id: video.id,
              displayName: video.displayName,
              sourceType: video.sourceType,
              filePath: video.filePath,
              fileName: video.fileName,
              duration: video.duration,
              durationSeconds: video.durationSeconds,
              resolution: video.resolution,
              fileSizeBytes: video.fileSizeBytes,
              format: video.format,
              thumbnailPath: video.thumbnailPath,
              progress: video.progress,
              lastWatched: video.lastWatched,
              lastPlayed: video.lastPlayed,
              addedDate: DateTime.now(),
              lastModified: video.lastModified,
              sourceDrive: video.sourceDrive,
            ),
          ));
    }
  }

  void _removeFromWatchLater(VideoItem video) {
    setState(() => _watchLater.removeWhere((v) => v.id == video.id));
  }

  void _toggleWatchLater(VideoItem video) {
    if (_isWatchLater(video)) {
      _removeFromWatchLater(video);
    } else {
      _addToWatchLater(video);
    }
  }

  // ---------------------------------------------------------------------------
  // Recently Played
  // ---------------------------------------------------------------------------
  void _addToRecentlyPlayed(VideoItem video) {
    setState(() {
      _recentlyPlayed.removeWhere((v) => v.id == video.id);
      _recentlyPlayed.insert(0, video);
    });
    _playbackService.saveHistory(_recentlyPlayed);
  }

  void _clearHistory() {
    setState(() => _recentlyPlayed.clear());
    _playbackService.saveHistory(_recentlyPlayed);
  }

  void _updateVideoProgress(VideoItem video, double progress, Duration position, Duration duration) {
    setState(() {
      final index = _recentlyPlayed.indexWhere((v) => v.id == video.id);
      
      final int durationSecs = duration.inSeconds;
      final hours = duration.inHours;
      final minutes = duration.inMinutes.remainder(60);
      final seconds = duration.inSeconds.remainder(60);
      final durationStr = hours > 0
          ? '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}'
          : '$minutes:${seconds.toString().padLeft(2, '0')}';

      final updatedVideo = VideoItem(
        id: video.id,
        displayName: video.displayName,
        sourceType: video.sourceType,
        filePath: video.filePath,
        fileName: video.fileName,
        duration: durationStr,
        durationSeconds: durationSecs,
        resolution: video.resolution,
        fileSizeBytes: video.fileSizeBytes,
        format: video.format,
        thumbnailPath: video.thumbnailPath,
        progress: progress,
        lastWatched: DateTime.now(),
        lastPlayed: video.lastPlayed ?? DateTime.now(),
        addedDate: video.addedDate,
        lastModified: video.lastModified,
        sourceDrive: video.sourceDrive,
      );

      if (index >= 0) {
        _recentlyPlayed[index] = updatedVideo;
      } else {
        _recentlyPlayed.insert(0, updatedVideo);
      }

      if (_selectedVideo?.id == video.id) {
        _selectedVideo = updatedVideo;
      }
    });
    _playbackService.saveHistory(_recentlyPlayed);
  }

  // ---------------------------------------------------------------------------
  // Navigation & Playback
  // ---------------------------------------------------------------------------
  ThemeMode get _materialThemeMode {
    switch (_themeMode) {
      case AppThemeMode.system:
        return ThemeMode.system;
      case AppThemeMode.light:
        return ThemeMode.light;
      case AppThemeMode.dark:
        return ThemeMode.dark;
    }
  }

  void _navigate(int index) {
    if (_currentIndex == 5 && index != 5 && !_pipActive) {
      _player?.pause();
    }
    setState(() {
      _currentIndex = index;
      if (index != 5) {
        _lastNonPlayerIndex = index;
      }
    });
  }

  void _playVideo(VideoItem video) {
    if (_player == null) {
      _player = Player(
        configuration: const PlayerConfiguration(
          bufferSize: 64 * 1024 * 1024, // 64 MB buffer to prevent buffering on network urls
        ),
      );
      _playerPlayingSubscription = _player!.stream.playing.listen((playing) {
        ThumbnailService.isPlaybackActive = playing;
      });
    }

    _videoController = VideoController(
      _player!,
      configuration: VideoControllerConfiguration(
        enableHardwareAcceleration: _settings.hardwareAcceleration,
      ),
    );
    
    final historyIndex = _recentlyPlayed.indexWhere((v) => v.id == video.id);
    VideoItem videoToPlay;

    if (video.forceStartOver) {
      videoToPlay = video;
      if (historyIndex >= 0) {
        _recentlyPlayed[historyIndex] = videoToPlay;
      }
    } else if (historyIndex >= 0) {
      videoToPlay = _recentlyPlayed[historyIndex];
      if (video.forceResume) {
        videoToPlay = VideoItem(
          id: videoToPlay.id,
          displayName: videoToPlay.displayName,
          sourceType: videoToPlay.sourceType,
          filePath: videoToPlay.filePath,
          fileName: videoToPlay.fileName,
          duration: videoToPlay.duration,
          durationSeconds: videoToPlay.durationSeconds,
          resolution: videoToPlay.resolution,
          fileSizeBytes: videoToPlay.fileSizeBytes,
          format: videoToPlay.format,
          thumbnailPath: videoToPlay.thumbnailPath,
          progress: videoToPlay.progress,
          lastWatched: videoToPlay.lastWatched,
          lastPlayed: videoToPlay.lastPlayed,
          addedDate: videoToPlay.addedDate,
          lastModified: videoToPlay.lastModified,
          sourceDrive: videoToPlay.sourceDrive,
          forceResume: true,
        );
      }
    } else {
      videoToPlay = video;
    }

    _addToRecentlyPlayed(videoToPlay);
    setState(() {
      _selectedVideo = videoToPlay;
      _forceResume = video.forceResume;
      _currentIndex = 5; // Player screen
      _pipActive = false; // Close PiP when loading the full player
    });
  }

  ThemeData _buildTheme(Brightness brightness) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorSchemeSeed: kPrimaryColor,
    );

    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: kPrimaryColor,
          foregroundColor: Colors.white,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: kPrimaryColor,
        thumbColor: kPrimaryColor,
        overlayColor: kPrimaryColor.withValues(alpha: 0.12),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video Player',
      debugShowCheckedModeBanner: false,
      themeMode: _materialThemeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: Scaffold(
        body: Stack(
          children: [
            _buildScreen(),
            if (_pipActive && _selectedVideo != null && _player != null && _videoController != null)
              Positioned(
                right: 24,
                bottom: 24,
                width: 320,
                height: 180,
                child: _FloatingPiP(
                  video: _selectedVideo!,
                  player: _player!,
                  videoController: _videoController!,
                  onClose: () {
                    setState(() {
                      _pipActive = false;
                    });
                    _player?.stop();
                  },
                  onRestore: () {
                    setState(() {
                      _pipActive = false;
                      _currentIndex = 5; // Restore to player screen
                    });
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  List<VideoItem> get _continueWatchingList {
    return _recentlyPlayed
        .where((v) => v.progress > 0.01 && v.progress < 0.95)
        .toList();
  }

  Widget _buildScreen() {
    switch (_currentIndex) {
      case 0:
        return HomeScreen(
          onNavigate: _navigate,
          scanService: _scanService,
          thumbnailService: _scanService.thumbnailService,
          recentVideos: _recentlyPlayed,
          continueWatching: _continueWatchingList,
          onVideoSelected: _playVideo,
          onAddToFavorites: _addToFavorites,
          onAddToWatchLater: _addToWatchLater,
        );
      case 1:
        return FavoritesScreen(
          onNavigate: _navigate,
          thumbnailService: _scanService.thumbnailService,
          videos: _favorites,
          onVideoSelected: _playVideo,
          onRemoveFavorite: _removeFromFavorites,
          onAddToWatchLater: _addToWatchLater,
        );
      case 2:
        return RecentlyPlayedScreen(
          onNavigate: _navigate,
          thumbnailService: _scanService.thumbnailService,
          videos: _recentlyPlayed,
          onVideoSelected: _playVideo,
        );
      case 3:
        return WatchLaterScreen(
          onNavigate: _navigate,
          thumbnailService: _scanService.thumbnailService,
          videos: _watchLater,
          onVideoSelected: _playVideo,
          onRemoveVideo: _removeFromWatchLater,
          onMoveToFavorites: (video) {
            _removeFromWatchLater(video);
            _addToFavorites(video);
          },
        );
      case 4:
        return SettingsScreen(
          onNavigate: _navigate,
          settings: _settings,
          onSettingsChanged: (newSettings) {
            setState(() {
              _settings = newSettings;
              _themeMode = newSettings.themeMode;
            });
            _settingsService.saveSettings(newSettings);
          },
          scanService: _scanService,
          favoriteCount: _favorites.length,
          recentlyPlayedCount: _recentlyPlayed.length,
          watchLaterCount: _watchLater.length,
          onClearHistory: _clearHistory,
        );
      case 5:
        if (_player == null || _videoController == null) {
          return const Center(child: CircularProgressIndicator());
        }
        Duration? initialPosition;
        if (_selectedVideo != null &&
            (_settings.autoResume || _forceResume) &&
            _selectedVideo!.progress > 0) {
          if (_selectedVideo!.durationSeconds != null) {
            initialPosition = Duration(seconds: (_selectedVideo!.progress * _selectedVideo!.durationSeconds!).round());
          } else if (_player!.state.duration.inSeconds > 0) {
            // Fallback: use the player's already-loaded duration
            initialPosition = Duration(
              milliseconds: (_selectedVideo!.progress * _player!.state.duration.inMilliseconds).round(),
            );
          }
        }

        return PlayerScreen(
          onNavigate: _navigate,
          video: _selectedVideo,
          player: _player!,
          videoController: _videoController!,
          settings: _settings,
          initialPosition: initialPosition,
          onSettingsChanged: (newSettings) {
            setState(() {
              _settings = newSettings;
              _themeMode = newSettings.themeMode;
            });
            _settingsService.saveSettings(newSettings);
          },
          onProgressUpdated: (progress, position, duration) {
            if (_selectedVideo != null) {
              _updateVideoProgress(_selectedVideo!, progress, position, duration);
            }
          },
          isFavorite: _selectedVideo != null && _isFavorite(_selectedVideo!),
          isWatchLater:
              _selectedVideo != null && _isWatchLater(_selectedVideo!),
          onToggleFavorite: () {
            if (_selectedVideo != null) _toggleFavorite(_selectedVideo!);
          },
          onToggleWatchLater: () {
            if (_selectedVideo != null) _toggleWatchLater(_selectedVideo!);
          },
          onPiPToggle: () {
            setState(() {
              _pipActive = true;
              _currentIndex = _lastNonPlayerIndex;
            });
          },
        );
      default:
        return HomeScreen(
          onNavigate: _navigate,
          scanService: _scanService,
          thumbnailService: _scanService.thumbnailService,
          recentVideos: _recentlyPlayed,
          continueWatching: _continueWatchingList,
          onVideoSelected: _playVideo,
          onAddToFavorites: _addToFavorites,
          onAddToWatchLater: _addToWatchLater,
        );
    }
  }
}

class _FloatingPiP extends StatefulWidget {
  const _FloatingPiP({
    required this.video,
    required this.player,
    required this.videoController,
    required this.onClose,
    required this.onRestore,
  });

  final VideoItem video;
  final Player player;
  final VideoController videoController;
  final VoidCallback onClose;
  final VoidCallback onRestore;

  @override
  State<_FloatingPiP> createState() => _FloatingPiPState();
}

class _FloatingPiPState extends State<_FloatingPiP> {
  bool _hovered = false;
  bool _isPlaying = false;
  double _position = 0.0;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;
  Duration _duration = Duration.zero;

  @override
  void initState() {
    super.initState();
    _isPlaying = widget.player.state.playing;
    _playingSub = widget.player.stream.playing.listen((playing) {
      if (mounted) setState(() => _isPlaying = playing);
    });
    
    _duration = widget.player.state.duration;
    _durationSub = widget.player.stream.duration.listen((dur) {
      if (mounted) setState(() => _duration = dur);
    });

    _positionSub = widget.player.stream.position.listen((pos) {
      if (mounted && _duration.inMilliseconds > 0) {
        setState(() {
          _position = (pos.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
        });
      }
    });
  }

  @override
  void dispose() {
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: kPrimaryColor.withValues(alpha: 0.5), width: 1.5),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 16,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Video(
              controller: widget.videoController,
              fill: Colors.black,
              controls: NoVideoControls,
            ),
            if (_hovered) ...[
              Container(color: Colors.black26),
              // Top Bar
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.video.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        icon: const Icon(Icons.open_in_full, color: Colors.white, size: 14),
                        tooltip: 'Restore Full Player',
                        onPressed: widget.onRestore,
                      ),
                      IconButton(
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        icon: const Icon(Icons.close, color: Colors.white, size: 14),
                        tooltip: 'Close PiP',
                        onPressed: widget.onClose,
                      ),
                    ],
                  ),
                ),
              ),
              // Bottom Controls
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: Colors.black54,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      IconButton(
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        icon: Icon(
                          _isPlaying ? Icons.pause : Icons.play_arrow,
                          color: Colors.white,
                          size: 16,
                        ),
                        onPressed: () => widget.player.playOrPause(),
                      ),
                      Expanded(
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 2,
                            activeTrackColor: kPrimaryColor,
                            inactiveTrackColor: Colors.white24,
                            thumbColor: kPrimaryColor,
                            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                            overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                          ),
                          child: Slider(
                            value: _position,
                            onChanged: (fraction) {
                              if (_duration.inMilliseconds > 0) {
                                widget.player.seek(
                                  Duration(
                                    milliseconds: (fraction * _duration.inMilliseconds).round(),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
