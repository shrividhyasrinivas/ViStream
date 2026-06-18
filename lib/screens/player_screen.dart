
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'screen_shared.dart';
import 'screen_widgets.dart';
import '../services/ai_audio_service.dart';
import '../services/settings_service.dart';
import '../services/network_video_resolver.dart';

/// Full desktop video player interface with controls and video information.
class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.onNavigate,
    required this.player,
    required this.videoController,
    this.video,
    required this.settings,
    this.initialPosition,
    required this.onSettingsChanged,
    required this.onProgressUpdated,
    this.isFavorite = false,
    this.isWatchLater = false,
    this.onToggleFavorite,
    this.onToggleWatchLater,
    this.onPiPToggle,
  });

  final ValueChanged<int> onNavigate;
  final Player player;
  final VideoController videoController;
  final VideoItem? video;
  final PlaybackSettings settings;
  final Duration? initialPosition;
  final ValueChanged<PlaybackSettings> onSettingsChanged;
  final void Function(double progress, Duration position, Duration duration) onProgressUpdated;
  final bool isFavorite;
  final bool isWatchLater;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onToggleWatchLater;
  final VoidCallback? onPiPToggle;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isFullscreen = false;
  final bool _isPiP = false;
  double _volume = 75;
  double _brightness = 0.8;
  double _playbackSpeed = 1.0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _isLoading = false;
  String? _loadError;
  DateTime? _lastProgressSaveTime;
  bool _isStopping = false;
  String? _resolvedPath;
  double? _ytDlpDownloadProgress;
  final AiAudioService _aiAudioService = AiAudioService();
  List<AiAudioTrack> _aiAudioTracks = const [];
  AiAudioTrack? _selectedAiAudioTrack;
  bool _isGeneratingAudio = false;
  String _audioGenerationStage = 'Generating audio...';
  int _audioGenerationProgress = 0;

  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;
  StreamSubscription<Duration>? _durationSub;

  VideoItem? get _video => widget.video;

  bool get _isCurrentVideoLoaded {
    final playlist = widget.player.state.playlist;
    if (playlist.index < 0 || playlist.index >= playlist.medias.length) {
      return false;
    }
    final currentMedia = playlist.medias[playlist.index];
    final path = widget.video?.filePath;
    if (path == null) return false;
    if (currentMedia.uri == path) return true;

    final isYoutube = path.contains('youtube.com') || path.contains('youtu.be');
    if (isYoutube && currentMedia.uri.contains('googlevideo.com')) {
      return true;
    }

    return currentMedia.uri == _resolvedPath;
  }

  @override
  void initState() {
    super.initState();
    _playingSub = widget.player.stream.playing.listen((playing) {
      if (mounted && !_isStopping) {
        setState(() => _isPlaying = playing);
        _reportProgress();
      }
    });
    _positionSub = widget.player.stream.position.listen((pos) {
      if (mounted && !_isStopping) {
        setState(() => _position = pos);
        _saveProgressIfNeeded();
      }
    });
    _durationSub = widget.player.stream.duration.listen((dur) {
      if (mounted && !_isStopping) setState(() => _duration = dur);
    });

    if (_isCurrentVideoLoaded) {
      _isPlaying = widget.player.state.playing;
      _playbackSpeed = widget.player.state.rate;
      _volume = widget.player.state.volume;
      _brightness = widget.settings.rememberBrightness ? widget.settings.brightness : 0.8;
      _isMuted = _volume == 0;
      _position = widget.player.state.position;
      _duration = widget.player.state.duration;

      // Handle seeking (Start Over vs Resume)
      if (widget.video?.progress == 0.0) {
        widget.player.seek(Duration.zero);
        if (!widget.player.state.playing) {
          widget.player.play();
        }
      } else {
        Duration? seekTo = widget.initialPosition;
        if (seekTo == null && widget.video != null && widget.video!.progress > 0 && (widget.settings.autoResume || widget.video!.forceResume)) {
          final totalDurationMs = widget.player.state.duration.inMilliseconds;
          if (totalDurationMs > 0) {
            seekTo = Duration(milliseconds: (widget.video!.progress * totalDurationMs).round());
          }
        }
        if (seekTo != null && seekTo > Duration.zero) {
          widget.player.seek(seekTo);
        }
        if (!widget.player.state.playing) {
          widget.player.play();
        }
      }
    } else {
      _playbackSpeed = widget.settings.defaultSpeed;
      _volume = widget.settings.rememberVolume ? widget.settings.volume : 75.0;
      _brightness = widget.settings.rememberBrightness ? widget.settings.brightness : 0.8;
      _isMuted = _volume == 0;
      _loadVideo();
    }
  }

  @override
  void didUpdateWidget(PlayerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.video?.id != widget.video?.id) {
      if (_duration.inMilliseconds > 0 && !_isStopping) {
        final progress = (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
        oldWidget.onProgressUpdated(progress, _position, _duration);
      }
      _loadVideo();
    }
  }

  void _saveProgressIfNeeded() {
    if (_duration.inMilliseconds <= 0) return;
    final now = DateTime.now();
    if (_lastProgressSaveTime == null || 
        now.difference(_lastProgressSaveTime!) > const Duration(seconds: 1)) {
      _lastProgressSaveTime = now;
      _reportProgress();
    }
  }

  void _reportProgress() {
    if (_isStopping) return;
    if (_duration.inMilliseconds <= 0) return;
    final progress = (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
    widget.onProgressUpdated(progress, _position, _duration);
  }

  Future<void> _loadVideo() async {
    final video = _video;
    if (video == null) return;

    _isStopping = false;

    // Reset settings to default if remember is off, or load saved config
    _playbackSpeed = widget.settings.defaultSpeed;
    _volume = widget.settings.rememberVolume ? widget.settings.volume : 75.0;
    _brightness = widget.settings.rememberBrightness ? widget.settings.brightness : 0.8;
    _isMuted = _volume == 0;

    setState(() {
      _isLoading = true;
      _loadError = null;
      _position = Duration.zero;
      _duration = Duration.zero;
      _resolvedPath = null;
      _ytDlpDownloadProgress = null;
      _aiAudioTracks = const [];
      _selectedAiAudioTrack = null;
    });

    try {
      await widget.player.stop();

      final path = video.filePath;
      if (path == null || path.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _loadError = 'No video path provided.';
          });
        }
        return;
      }

      String playPath = path;
      final isNetworkUrl = path.startsWith('http://') || path.startsWith('https://');

      if (isNetworkUrl) {
        // Check network availability
        final hasNet = await NetworkVideoResolver.isNetworkAvailable();
        if (!hasNet) {
          if (mounted) {
            setState(() {
              _isLoading = false;
              _loadError = 'no_network';
            });
          }
          return;
        }

        // Determine if yt-dlp is needed to resolve this link
        final isYoutube = path.contains('youtube.com') || path.contains('youtu.be');
        final isInstagram = path.contains('instagram.com');
        final isFacebook = path.contains('facebook.com');
        final isVimeo = path.contains('vimeo.com');
        final isDailymotion = path.contains('dailymotion.com');
        final isDirectFile = path.endsWith('.mp4') || 
                             path.endsWith('.m3u8') || 
                             path.endsWith('.mkv') || 
                             path.endsWith('.webm') || 
                             path.endsWith('.avi');

        final needsYtDlp = isYoutube || isInstagram || isFacebook || isVimeo || isDailymotion || !isDirectFile;

        if (needsYtDlp) {
          // Check if yt-dlp is installed
          if (!await NetworkVideoResolver.isYtDlpInstalled()) {
            if (mounted) {
              setState(() {
                _ytDlpDownloadProgress = 0.0;
              });
            }
            try {
              await NetworkVideoResolver.downloadYtDlp(
                onProgress: (progress) {
                  if (mounted) {
                    setState(() {
                      _ytDlpDownloadProgress = progress;
                    });
                  }
                },
              );
            } catch (e) {
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _loadError = 'Failed to prepare streaming utilities: $e';
                });
              }
              return;
            } finally {
              if (mounted) {
                setState(() {
                  _ytDlpDownloadProgress = null;
                });
              }
            }
          }

          // Resolve the URL using yt-dlp
          try {
            playPath = await NetworkVideoResolver.resolveUrl(path);
          } catch (e) {
            if (isYoutube || isInstagram || isFacebook) {
              if (mounted) {
                setState(() {
                  _isLoading = false;
                  _loadError = 'Failed to extract video stream link: $e';
                });
              }
              return;
            } else {
              // Fallback to original URL
              playPath = path;
            }
          }
        }
      }

      final exists = isNetworkUrl || File(playPath).existsSync();

      if (exists) {
        if (mounted) {
          setState(() {
            _resolvedPath = playPath;
          });
        }
        await widget.player.open(Media(playPath), play: false);
        await widget.player.setVolume(_volume);
        await widget.player.setRate(_playbackSpeed);
        await widget.player.setAudioTrack(AudioTrack.auto());
        unawaited(_loadExistingAudioTracks(path));

        // Handle seeking (Start Over vs Resume)
        final progress = widget.video?.progress ?? 0.0;
        final shouldResume = progress > 0.0 && (widget.settings.autoResume || (widget.video?.forceResume ?? false));

        if (shouldResume) {
          Duration? seekTo = widget.initialPosition;
          
          try {
            // Wait a brief moment to allow media_kit to clear any previous media state
            await Future.delayed(const Duration(milliseconds: 200));
            // Wait for media duration to be loaded (max 10 seconds, especially for network videos)
            final duration = await widget.player.stream.duration
                .firstWhere((dur) => dur > Duration.zero)
                .timeout(const Duration(seconds: 10));
            
            if (seekTo == null || seekTo == Duration.zero) {
              seekTo = Duration(milliseconds: (progress * duration.inMilliseconds).round());
            }
          } catch (e) {
            debugPrint("Failed to resolve video duration for resume: $e");
          }

          if (seekTo != null && seekTo > Duration.zero) {
            // Seek while paused
            await widget.player.seek(seekTo);
            // Brief pause to allow the seek target to be registered
            await Future.delayed(const Duration(milliseconds: 200));
          }
        } else {
          await widget.player.seek(Duration.zero);
        }
        if (mounted) setState(() => _isLoading = false);
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
            _loadError = 'Video file not found at:\n$playPath';
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadError = 'Failed to load video: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    _reportProgress();
    _isStopping = true;
    _playingSub?.cancel();
    _positionSub?.cancel();
    _durationSub?.cancel();
    super.dispose();
  }

  void _togglePlay() {
    if (widget.player.state.playing) {
      widget.player.pause();
    } else {
      widget.player.play();
    }
  }

  void _seekForward() {
    widget.player.seek(_position + const Duration(seconds: 10));
  }

  void _seekBackward() {
    widget.player.seek(_position - const Duration(seconds: 10));
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (!widget.settings.keyboardShortcuts) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    switch (event.logicalKey) {
      case LogicalKeyboardKey.space:
        _togglePlay();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
        _seekBackward();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowRight:
        _seekForward();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowUp:
        _setVolume((_volume + 5).clamp(0, 100));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowDown:
        _setVolume((_volume - 5).clamp(0, 100));
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyF:
        setState(() => _isFullscreen = !_isFullscreen);
        return KeyEventResult.handled;
      case LogicalKeyboardKey.keyM:
        _toggleMute();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.escape:
        if (_isFullscreen) setState(() => _isFullscreen = false);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  void _setVolume(double value) {
    setState(() {
      _volume = value;
      _isMuted = value == 0;
    });
    widget.player.setVolume(value);
    if (widget.settings.rememberVolume) {
      widget.onSettingsChanged(widget.settings.copyWith(volume: value));
    }
  }

  void _toggleMute() {
    setState(() => _isMuted = !_isMuted);
    widget.player.setVolume(_isMuted ? 0 : _volume);
  }

  Future<void> _loadExistingAudioTracks(String videoPath) async {
    if (videoPath.startsWith('http://') || videoPath.startsWith('https://')) {
      return;
    }
    try {
      final tracks = await _aiAudioService.listTracks(videoPath);
      if (mounted) {
        setState(() => _aiAudioTracks = tracks);
      }
    } catch (e) {
      debugPrint('Failed to load AI audio tracks: $e');
    }
  }

  Future<void> _switchAudioTrack(AiAudioTrack? track) async {
    try {
      if (track == null) {
        await widget.player.setAudioTrack(AudioTrack.auto());
      } else {
        await widget.player.setAudioTrack(
          AudioTrack.uri(
            track.filePath,
            title: track.label,
            language: track.language.code,
          ),
        );
      }
      if (mounted) {
        setState(() => _selectedAiAudioTrack = track);
        showAppSnackBar(context, track?.label ?? 'Original audio selected');
      }
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, 'Could not switch audio track: $e');
      }
    }
  }

  Future<void> _showGenerateAudioDialog() async {
    if (_isGeneratingAudio) {
      showAppSnackBar(context, 'AI audio generation is already running.');
      return;
    }
    final video = _video;
    final path = video?.filePath;
    if (path == null || path.isEmpty) {
      showAppSnackBar(context, 'Open a local video before generating audio.');
      return;
    }
    if (path.startsWith('http://') || path.startsWith('https://')) {
      showAppSnackBar(context, 'AI audio generation currently supports local video files.');
      return;
    }

    final language = await showDialog<AiAudioLanguage>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Choose Language'),
        children: AiAudioLanguage.values
            .map(
              (language) => SimpleDialogOption(
                onPressed: () => Navigator.of(context).pop(language),
                child: Row(
                  children: [
                    const Icon(Icons.record_voice_over_outlined),
                    const SizedBox(width: 12),
                    Text(language.label),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (language == null || !mounted) return;

    AiAudioTrack? existing;
    for (final track in _aiAudioTracks) {
      if (track.language == language) {
        existing = track;
        break;
      }
    }
    if (existing != null) {
      await _switchAudioTrack(existing);
      return;
    }

    setState(() {
      _isGeneratingAudio = true;
      _audioGenerationStage = 'Generating Audio...';
      _audioGenerationProgress = 0;
    });
    unawaited(_showAudioProgressDialog());

    try {
      AiAudioTrack? generatedTrack;
      await for (final status in _aiAudioService.generateTrack(
        videoPath: path,
        language: language,
      )) {
        if (!mounted) return;
        setState(() {
          _audioGenerationStage = status.stage;
          _audioGenerationProgress = status.progress;
        });
        if (status.isFailed) {
          throw SocketException(status.error ?? 'Audio generation failed.');
        }
        if (status.track != null) {
          generatedTrack = status.track;
        }
      }

      if (generatedTrack == null) {
        throw const SocketException('The backend did not return a generated audio file.');
      }
      final updatedTracks = await _aiAudioService.listTracks(path);
      if (!mounted) return;
      setState(() => _aiAudioTracks = updatedTracks);
      final trackToSelect = updatedTracks.firstWhere(
        (track) => track.language == generatedTrack!.language,
        orElse: () => generatedTrack!,
      );
      await _switchAudioTrack(trackToSelect);
      if (mounted) showAppSnackBar(context, '${trackToSelect.label} created.');
    } catch (e) {
      if (mounted) {
        showAppSnackBar(context, _friendlyAudioError(e));
      }
    } finally {
      if (mounted) {
        setState(() => _isGeneratingAudio = false);
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  Future<void> _showAudioProgressDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _AudioProgressDialog(
        stage: () => _audioGenerationStage,
        progress: () => _audioGenerationProgress,
      ),
    );
  }

  String _friendlyAudioError(Object error) {
    final message = error.toString().replaceFirst('SocketException: ', '');
    if (message.contains('Connection refused') || message.contains('did not respond')) {
      return 'Start the AI backend first: uvicorn app:app --reload from the backend folder.';
    }
    if (message.contains('FFmpeg')) {
      return 'FFmpeg is required for AI audio generation. Install it and restart the backend.';
    }
    return message;
  }

  void _seek(double fraction) {
    if (_duration.inMilliseconds > 0) {
      widget.player.seek(
        Duration(
          milliseconds: (fraction * _duration.inMilliseconds).round(),
        ),
      );
    }
  }

  void _stop() async {
    if (_isStopping) return;
    _reportProgress();
    _isStopping = true;
    await widget.player.stop();
    if (mounted) {
      setState(() => _position = Duration.zero);
    }
  }

  double get _positionFraction {
    if (_duration.inMilliseconds <= 0) return 0;
    return (_position.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0);
  }

  String get _currentTimeLabel => _formatDuration(_position);
  String get _durationLabel {
    if (_duration.inMilliseconds > 0) {
      return _formatDuration(_duration);
    }
    return _video?.duration ?? '--:--';
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final video = _video;

    if (_isFullscreen && video != null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Focus(
          autofocus: true,
          onKeyEvent: _handleKey,
            child: _VideoArea(
              video: video,
              videoController: widget.videoController,
              isPlaying: _isPlaying,
              isLoading: _isLoading,
              loadError: _loadError,
              position: _positionFraction,
              currentTime: _currentTimeLabel,
              duration: _durationLabel,
              isFullscreen: true,
              isPiP: _isPiP,
              volume: _volume / 100,
              isMuted: _isMuted,
              brightness: _brightness,
              playbackSpeed: _playbackSpeed,
              aiAudioTracks: _aiAudioTracks,
              selectedAiAudioTrack: _selectedAiAudioTrack,
              isGeneratingAudio: _isGeneratingAudio,
              onTogglePlay: _togglePlay,
              onSeek: _seek,
              onPrevious: () => showAppSnackBar(context, 'Previous video'),
              onBackward: _seekBackward,
              onForward: _seekForward,
              onNext: () => showAppSnackBar(context, 'Next video'),
              onStop: _stop,
              onVolumeChanged: (v) => _setVolume(v * 100),
              onMuteToggle: _toggleMute,
              onBrightnessChanged: (v) {
                setState(() => _brightness = v);
                if (widget.settings.rememberBrightness) {
                  widget.onSettingsChanged(widget.settings.copyWith(brightness: v));
                }
              },
              onSpeedChanged: (v) async {
                setState(() => _playbackSpeed = v);
                await widget.player.setRate(v);
              },
              onGenerateAudioTrack: _showGenerateAudioDialog,
              onAudioTrackChanged: _switchAudioTrack,
              onFullscreenToggle: () => setState(() => _isFullscreen = false),
              onPiPToggle: () {
                setState(() => _isFullscreen = false);
                widget.onPiPToggle?.call();
              },
              onBack: () {
                setState(() => _isFullscreen = false);
                _stop();
                widget.onNavigate(0);
              },
              onRetry: _loadVideo,
              ytDlpProgress: _ytDlpDownloadProgress,
            ),
        ),
      );
    }

    return DesktopShell(
      selectedIndex: 0,
      onNavigate: widget.onNavigate,
      child: video == null
          ? const Center(
              child: EmptyStateView(
                title: 'No Video Loaded',
                subtitle: 'Select a file from the local library or open a URL.',
                icon: Icons.play_disabled_outlined,
              ),
            )
          : Focus(
              autofocus: true,
              onKeyEvent: _handleKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          tooltip: 'Back to Home',
                          style: IconButton.styleFrom(
                            hoverColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                          ),
                          onPressed: () {
                            _stop();
                            widget.onNavigate(0);
                          },
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            video.displayName,
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _VideoArea(
                      video: video,
                      videoController: widget.videoController,
                      isPlaying: _isPlaying,
                      isLoading: _isLoading,
                      loadError: _loadError,
                      position: _positionFraction,
                      currentTime: _currentTimeLabel,
                      duration: _durationLabel,
                      isFullscreen: false,
                      isPiP: _isPiP,
                      volume: _volume / 100,
                      isMuted: _isMuted,
                      brightness: _brightness,
                      playbackSpeed: _playbackSpeed,
                      aiAudioTracks: _aiAudioTracks,
                      selectedAiAudioTrack: _selectedAiAudioTrack,
                      isGeneratingAudio: _isGeneratingAudio,
                      onTogglePlay: _togglePlay,
                      onSeek: _seek,
                      onPrevious: () => showAppSnackBar(context, 'Previous video'),
                      onBackward: _seekBackward,
                      onForward: _seekForward,
                      onNext: () => showAppSnackBar(context, 'Next video'),
                      onStop: _stop,
                      onVolumeChanged: (v) => _setVolume(v * 100),
                      onMuteToggle: _toggleMute,
                      onBrightnessChanged: (v) {
                        setState(() => _brightness = v);
                        if (widget.settings.rememberBrightness) {
                          widget.onSettingsChanged(widget.settings.copyWith(brightness: v));
                        }
                      },
                      onSpeedChanged: (v) async {
                        setState(() => _playbackSpeed = v);
                        await widget.player.setRate(v);
                      },
                      onGenerateAudioTrack: _showGenerateAudioDialog,
                      onAudioTrackChanged: _switchAudioTrack,
                      onFullscreenToggle: () => setState(() => _isFullscreen = true),
                      onPiPToggle: widget.onPiPToggle ?? () {},
                      onBack: () {
                        _stop();
                        widget.onNavigate(0);
                      },
                      onRetry: _loadVideo,
                      ytDlpProgress: _ytDlpDownloadProgress,
                    ),
                    const SizedBox(height: 24),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final isWide = constraints.maxWidth > 900;
                        if (isWide) {
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: _VideoInfoPanel(
                                  video: video,
                                  duration: _durationLabel,
                                ),
                              ),
                              const SizedBox(width: 20),
                              Expanded(
                                child: _ActionsPanel(
                                  video: video,
                                  isFavorite: widget.isFavorite,
                                  isWatchLater: widget.isWatchLater,
                                  onToggleFavorite: widget.onToggleFavorite,
                                  onToggleWatchLater: widget.onToggleWatchLater,
                                  onGenerateAudioTrack: _showGenerateAudioDialog,
                                  isGeneratingAudio: _isGeneratingAudio,
                                ),
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            _VideoInfoPanel(
                              video: video,
                              duration: _durationLabel,
                            ),
                            const SizedBox(height: 20),
                            _ActionsPanel(
                              video: video,
                              isFavorite: widget.isFavorite,
                              isWatchLater: widget.isWatchLater,
                              onToggleFavorite: widget.onToggleFavorite,
                              onToggleWatchLater: widget.onToggleWatchLater,
                              onGenerateAudioTrack: _showGenerateAudioDialog,
                              isGeneratingAudio: _isGeneratingAudio,
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _VideoArea extends StatefulWidget {
  const _VideoArea({
    required this.video,
    required this.videoController,
    required this.isPlaying,
    required this.isLoading,
    required this.loadError,
    required this.position,
    required this.currentTime,
    required this.duration,
    required this.isFullscreen,
    required this.isPiP,
    required this.volume,
    required this.isMuted,
    required this.brightness,
    required this.playbackSpeed,
    required this.aiAudioTracks,
    required this.selectedAiAudioTrack,
    required this.isGeneratingAudio,
    required this.onTogglePlay,
    required this.onSeek,
    required this.onPrevious,
    required this.onBackward,
    required this.onForward,
    required this.onNext,
    required this.onStop,
    required this.onVolumeChanged,
    required this.onMuteToggle,
    required this.onBrightnessChanged,
    required this.onSpeedChanged,
    required this.onGenerateAudioTrack,
    required this.onAudioTrackChanged,
    required this.onFullscreenToggle,
    required this.onPiPToggle,
    required this.onBack,
    this.onRetry,
    this.ytDlpProgress,
  });

  final VideoItem video;
  final VideoController videoController;
  final bool isPlaying;
  final bool isLoading;
  final String? loadError;
  final double position;
  final String currentTime;
  final String duration;
  final bool isFullscreen;
  final bool isPiP;
  final double volume;
  final bool isMuted;
  final double brightness;
  final double playbackSpeed;
  final List<AiAudioTrack> aiAudioTracks;
  final AiAudioTrack? selectedAiAudioTrack;
  final bool isGeneratingAudio;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSeek;
  final VoidCallback onPrevious;
  final VoidCallback onBackward;
  final VoidCallback onForward;
  final VoidCallback onNext;
  final VoidCallback onStop;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onMuteToggle;
  final ValueChanged<double> onBrightnessChanged;
  final ValueChanged<double> onSpeedChanged;
  final VoidCallback onGenerateAudioTrack;
  final ValueChanged<AiAudioTrack?> onAudioTrackChanged;
  final VoidCallback onFullscreenToggle;
  final VoidCallback onPiPToggle;
  final VoidCallback onBack;
  final VoidCallback? onRetry;
  final double? ytDlpProgress;

  @override
  State<_VideoArea> createState() => _VideoAreaState();
}

class _VideoAreaState extends State<_VideoArea> {
  bool _hovered = false;
  Timer? _hideTimer;

  @override
  void dispose() {
    _hideTimer?.cancel();
    super.dispose();
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && widget.isPlaying) {
        setState(() => _hovered = false);
      }
    });
  }

  void _onMouseMove() {
    if (!_hovered) {
      setState(() => _hovered = true);
    }
    _startHideTimer();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => _onMouseMove(),
      onHover: (_) => _onMouseMove(),
      onExit: (_) {
        _hideTimer?.cancel();
        setState(() => _hovered = false);
      },
      child: GestureDetector(
        onTap: widget.onTogglePlay,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(widget.isFullscreen ? 0 : 16),
            boxShadow: [
              if (!widget.isFullscreen)
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.loadError == null && !widget.isLoading)
                  ColorFiltered(
                    colorFilter: ColorFilter.matrix([
                      widget.brightness, 0, 0, 0, 0,
                      0, widget.brightness, 0, 0, 0,
                      0, 0, widget.brightness, 0, 0,
                      0, 0, 0, 1, 0,
                    ]),
                    child: Video(
                      controller: widget.videoController,
                      fill: Colors.black,
                      controls: NoVideoControls,
                    ),
                  ),
                if (widget.isLoading)
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(color: Colors.white),
                        if (widget.ytDlpProgress != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            'Downloading streaming helper... ${(widget.ytDlpProgress! * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ] else ...[
                          const SizedBox(height: 16),
                          const Text(
                            'Loading Video...',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ]
                      ],
                    ),
                  ),
                if (widget.loadError != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: widget.loadError == 'no_network'
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withValues(alpha: 0.15),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.red.withValues(alpha: 0.4),
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.wifi_off_rounded,
                                    color: Colors.redAccent,
                                    size: 48,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'No Network Connection',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'An internet connection is required to play online videos. Please check your connection and try again.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 24),
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: kPrimaryColor,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 0,
                                  ),
                                  onPressed: widget.onRetry,
                                  icon: const Icon(Icons.refresh_rounded, size: 20),
                                  label: const Text(
                                    'Retry Connection',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline,
                                  color: Colors.white70,
                                  size: 48,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  widget.loadError!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                    ),
                  ),
                if (!widget.isPlaying &&
                    !widget.isLoading &&
                    widget.loadError == null)
                  IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          color: Colors.white,
                          size: 56,
                        ),
                      ),
                    ),
                  ),
                if (_hovered || !widget.isPlaying || widget.isLoading || widget.loadError != null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.8),
                            Colors.black.withValues(alpha: 0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipOval(
                            child: Material(
                              color: Colors.black54,
                              child: IconButton(
                                icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                                tooltip: 'Back to Home',
                                onPressed: widget.onBack,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          SourceBadge(sourceType: widget.video.sourceType),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.video.displayName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          ClipOval(
                            child: Material(
                              color: Colors.black54,
                              child: IconButton(
                                icon: const Icon(Icons.close, color: Colors.white, size: 20),
                                tooltip: 'Close Video',
                                onPressed: widget.onBack,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_hovered || !widget.isPlaying || widget.isLoading || widget.loadError != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: GestureDetector(
                      onTap: () {},
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.85),
                              Colors.black.withValues(alpha: 0.4),
                              Colors.transparent,
                            ],
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Text(
                                  widget.currentTime,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 4,
                                      activeTrackColor: kPrimaryColor,
                                      inactiveTrackColor: Colors.white30,
                                      thumbColor: kPrimaryColor,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6,
                                      ),
                                      overlayShape: const RoundSliderOverlayShape(
                                        overlayRadius: 12,
                                      ),
                                    ),
                                    child: Slider(
                                      value: widget.position,
                                      onChanged: widget.onSeek,
                                    ),
                                  ),
                                ),
                                Text(
                                  widget.duration,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _OverlayButton(
                                  icon: widget.isPlaying
                                      ? Icons.pause
                                      : Icons.play_arrow,
                                  tooltip: widget.isPlaying ? 'Pause' : 'Play',
                                  onPressed: widget.onTogglePlay,
                                ),
                                _OverlayButton(
                                  icon: Icons.skip_previous,
                                  tooltip: 'Previous',
                                  onPressed: widget.onPrevious,
                                ),
                                _OverlayButton(
                                  icon: Icons.replay_10,
                                  tooltip: 'Backward 10 Seconds',
                                  onPressed: widget.onBackward,
                                ),
                                _OverlayButton(
                                  icon: Icons.forward_10,
                                  tooltip: 'Forward 10 Seconds',
                                  onPressed: widget.onForward,
                                ),
                                _OverlayButton(
                                  icon: Icons.skip_next,
                                  tooltip: 'Next',
                                  onPressed: widget.onNext,
                                ),
                                _OverlayButton(
                                  icon: Icons.stop_circle_outlined,
                                  tooltip: 'Stop',
                                  onPressed: widget.onStop,
                                ),
                                const SizedBox(width: 8),
                                _OverlayVolumeControl(
                                  volume: widget.volume,
                                  isMuted: widget.isMuted,
                                  onVolumeChanged: widget.onVolumeChanged,
                                  onMuteToggle: widget.onMuteToggle,
                                ),
                                const Spacer(),
                                _OverlaySliderControl(
                                  icon: Icons.brightness_6_outlined,
                                  tooltip: 'Brightness',
                                  value: widget.brightness,
                                  onChanged: widget.onBrightnessChanged,
                                ),
                                const SizedBox(width: 8),
                                _OverlaySpeedSelector(
                                  speed: widget.playbackSpeed,
                                  onChanged: widget.onSpeedChanged,
                                ),
                                const SizedBox(width: 8),
                                _OverlayAudioTrackSelector(
                                  tracks: widget.aiAudioTracks,
                                  selectedTrack: widget.selectedAiAudioTrack,
                                  isGenerating: widget.isGeneratingAudio,
                                  onGenerate: widget.onGenerateAudioTrack,
                                  onChanged: widget.onAudioTrackChanged,
                                ),
                                const SizedBox(width: 8),
                                _OverlayButton(
                                  icon: Icons.picture_in_picture_alt_outlined,
                                  tooltip: 'Picture-in-Picture',
                                  onPressed: widget.onPiPToggle,
                                  isActive: widget.isPiP,
                                ),
                                _OverlayButton(
                                  icon: widget.isFullscreen
                                      ? Icons.fullscreen_exit
                                      : Icons.fullscreen,
                                  tooltip: 'Fullscreen',
                                  onPressed: widget.onFullscreenToggle,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OverlayButton extends StatefulWidget {
  const _OverlayButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.isActive = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool isActive;

  @override
  State<_OverlayButton> createState() => _OverlayButtonState();
}

class _OverlayButtonState extends State<_OverlayButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Tooltip(
        message: widget.tooltip,
        child: IconButton(
          onPressed: widget.onPressed,
          icon: Icon(widget.icon, size: 20),
          style: IconButton.styleFrom(
            foregroundColor: widget.isActive ? kPrimaryColor : Colors.white,
            backgroundColor: _hovered ? Colors.white.withValues(alpha: 0.15) : Colors.transparent,
          ),
        ),
      ),
    );
  }
}

class _AudioProgressDialog extends StatefulWidget {
  const _AudioProgressDialog({
    required this.stage,
    required this.progress,
  });

  final String Function() stage;
  final int Function() progress;

  @override
  State<_AudioProgressDialog> createState() => _AudioProgressDialogState();
}

class _AudioProgressDialogState extends State<_AudioProgressDialog> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.progress().clamp(0, 100);
    return AlertDialog(
      title: const Text('Generating AI Audio'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.stage()),
          const SizedBox(height: 16),
          LinearProgressIndicator(
            value: progress <= 0 ? null : (progress / 100).toDouble(),
          ),
          const SizedBox(height: 8),
          Text('$progress%'),
        ],
      ),
    );
  }
}

class _OverlayVolumeControl extends StatefulWidget {
  const _OverlayVolumeControl({
    required this.volume,
    required this.isMuted,
    required this.onVolumeChanged,
    required this.onMuteToggle,
  });

  final double volume;
  final bool isMuted;
  final ValueChanged<double> onVolumeChanged;
  final VoidCallback onMuteToggle;

  @override
  State<_OverlayVolumeControl> createState() => _OverlayVolumeControlState();
}

class _OverlayVolumeControlState extends State<_OverlayVolumeControl> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _OverlayButton(
            icon: widget.isMuted ? Icons.volume_off : Icons.volume_up,
            tooltip: 'Mute',
            onPressed: widget.onMuteToggle,
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: _hovered ? 80 : 0,
            curve: Curves.easeInOut,
            decoration: const BoxDecoration(),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: 80,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white30,
                  thumbColor: Colors.white,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                ),
                child: Slider(
                  value: widget.isMuted ? 0 : widget.volume,
                  onChanged: widget.onVolumeChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlaySliderControl extends StatefulWidget {
  const _OverlaySliderControl({
    required this.icon,
    required this.tooltip,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String tooltip;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_OverlaySliderControl> createState() => _OverlaySliderControlState();
}

class _OverlaySliderControlState extends State<_OverlaySliderControl> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: widget.tooltip,
            child: Icon(widget.icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 4),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: _hovered ? 80 : 0,
            curve: Curves.easeInOut,
            decoration: const BoxDecoration(),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: 80,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 3,
                  activeTrackColor: Colors.white,
                  inactiveTrackColor: Colors.white30,
                  thumbColor: Colors.white,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 4),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                ),
                child: Slider(
                  value: widget.value,
                  onChanged: widget.onChanged,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlaySpeedSelector extends StatelessWidget {
  const _OverlaySpeedSelector({
    required this.speed,
    required this.onChanged,
  });

  final double speed;
  final ValueChanged<double> onChanged;

  static const _speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<double>(
      tooltip: 'Playback Speed',
      initialValue: speed,
      onSelected: onChanged,
      color: Colors.grey[900],
      itemBuilder: (context) => _speeds
          .map(
            (s) => PopupMenuItem(
              value: s,
              child: Text(
                '${s}x',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white54),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.speed, color: Colors.white, size: 14),
            const SizedBox(width: 4),
            Text(
              '${speed}x',
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayAudioTrackSelector extends StatelessWidget {
  const _OverlayAudioTrackSelector({
    required this.tracks,
    required this.selectedTrack,
    required this.isGenerating,
    required this.onGenerate,
    required this.onChanged,
  });

  final List<AiAudioTrack> tracks;
  final AiAudioTrack? selectedTrack;
  final bool isGenerating;
  final VoidCallback onGenerate;
  final ValueChanged<AiAudioTrack?> onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Audio Tracks',
      color: Colors.grey[900],
      enabled: !isGenerating,
      onSelected: (value) {
        if (value == 'generate') {
          onGenerate();
          return;
        }
        if (value == 'original') {
          onChanged(null);
          return;
        }
        for (final track in tracks) {
          if (track.language.code == value) {
            onChanged(track);
            return;
          }
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'original',
          child: _AudioMenuItem(
            label: 'Original Audio',
            selected: selectedTrack == null,
          ),
        ),
        ...tracks.map(
          (track) => PopupMenuItem(
            value: track.language.code,
            child: _AudioMenuItem(
              label: track.label,
              selected: selectedTrack?.language == track.language,
            ),
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'generate',
          child: Row(
            children: [
              Icon(
                isGenerating ? Icons.hourglass_top : Icons.auto_awesome,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 10),
              Text(
                isGenerating ? 'Generating Audio...' : 'Generate Audio Track',
                style: const TextStyle(color: Colors.white),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white54),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isGenerating ? Icons.hourglass_top : Icons.graphic_eq,
              color: selectedTrack == null ? Colors.white : kPrimaryColor,
              size: 14,
            ),
            const SizedBox(width: 4),
            Text(
              selectedTrack?.language.label ?? 'Audio',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AudioMenuItem extends StatelessWidget {
  const _AudioMenuItem({
    required this.label,
    required this.selected,
  });

  final String label;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          selected ? Icons.check : Icons.music_note_outlined,
          color: selected ? kPrimaryColor : Colors.white,
          size: 18,
        ),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: Colors.white)),
      ],
    );
  }
}

class _VideoInfoPanel extends StatelessWidget {
  const _VideoInfoPanel({
    required this.video,
    required this.duration,
  });

  final VideoItem video;
  final String duration;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DesktopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Video Information',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 20),
          _InfoRow(
            label: 'File Name',
            value: video.fileName ?? video.displayName,
          ),
          if (video.filePath != null)
            _InfoRow(label: 'File Path', value: video.filePath!),
          _InfoRow(label: 'Resolution', value: video.resolution ?? 'Unknown'),
          _InfoRow(label: 'Duration', value: duration),
          _InfoRow(label: 'File Size', value: video.fileSize ?? 'Unknown'),
          _InfoRow(label: 'Video Format', value: video.format ?? 'Unknown'),
          _InfoRow(label: 'Source Type', value: video.sourceType.label),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionsPanel extends StatelessWidget {
  const _ActionsPanel({
    required this.video,
    this.isFavorite = false,
    this.isWatchLater = false,
    this.onToggleFavorite,
    this.onToggleWatchLater,
    this.onGenerateAudioTrack,
    this.isGeneratingAudio = false,
  });

  final VideoItem video;
  final bool isFavorite;
  final bool isWatchLater;
  final VoidCallback? onToggleFavorite;
  final VoidCallback? onToggleWatchLater;
  final VoidCallback? onGenerateAudioTrack;
  final bool isGeneratingAudio;

  void _openFileLocation(BuildContext context) {
    final path = video.filePath;
    if (path == null) return;

    try {
      if (Platform.isWindows) {
        Process.run('explorer.exe', ['/select,', path]);
      } else if (Platform.isMacOS) {
        Process.run('open', ['-R', path]);
      } else {
        // Linux â€” open the containing directory
        final sep = path.contains('/') ? '/' : '\\';
        final dir = path.substring(0, path.lastIndexOf(sep));
        Process.run('xdg-open', [dir]);
      }
    } catch (e) {
      showAppSnackBar(context, 'Could not open file location: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DesktopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Actions',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ActionButton(
                icon: isFavorite ? Icons.favorite : Icons.favorite_outline,
                label: isFavorite ? 'Remove Favorite' : 'Favorite',
                onPressed: () {
                  onToggleFavorite?.call();
                  showAppSnackBar(
                    context,
                    isFavorite ? 'Removed from favorites' : 'Added to favorites',
                  );
                },
              ),
              _ActionButton(
                icon: isWatchLater
                    ? Icons.watch_later
                    : Icons.watch_later_outlined,
                label: isWatchLater ? 'Remove Watch Later' : 'Watch Later',
                onPressed: () {
                  onToggleWatchLater?.call();
                  showAppSnackBar(
                    context,
                    isWatchLater
                        ? 'Removed from Watch Later'
                        : 'Added to Watch Later',
                  );
                },
              ),
              if (video.filePath != null &&
                  !video.filePath!.startsWith('http'))
                _ActionButton(
                  icon: Icons.folder_open_outlined,
                  label: 'Open File Location',
                  onPressed: () => _openFileLocation(context),
                ),
              if (video.filePath != null &&
                  !video.filePath!.startsWith('http'))
                _ActionButton(
                  icon: isGeneratingAudio
                      ? Icons.hourglass_top
                      : Icons.auto_awesome,
                  label: isGeneratingAudio
                      ? 'Generating Audio...'
                      : 'Generate Audio Track',
                  onPressed: onGenerateAudioTrack ?? () {},
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: OutlinedButton.icon(
          onPressed: widget.onPressed,
          icon: Icon(widget.icon, size: 18),
          label: Text(widget.label),
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
    );
  }
}
