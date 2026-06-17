import 'package:flutter/material.dart';

import '../services/thumbnail_service.dart';
import 'local_library_panel.dart';
import 'screen_shared.dart';
import 'screen_widgets.dart';

enum HomeSection { localStorage, onlineUrl }

/// Central dashboard for accessing local videos and online video streams.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.onNavigate,
    required this.scanService,
    this.thumbnailService,
    this.recentVideos = const [],
    this.continueWatching = const [],
    this.onVideoSelected,
    this.onAddToFavorites,
    this.onAddToWatchLater,
  });

  final ValueChanged<int> onNavigate;
  final LocalVideoScanService scanService;
  final ThumbnailService? thumbnailService;
  final List<VideoItem> recentVideos;
  final List<VideoItem> continueWatching;
  final ValueChanged<VideoItem>? onVideoSelected;
  final ValueChanged<VideoItem>? onAddToFavorites;
  final ValueChanged<VideoItem>? onAddToWatchLater;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  HomeSection _currentSection = HomeSection.localStorage;
  UrlValidationState _urlState = UrlValidationState.empty;
  final _urlController = TextEditingController();

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  String _normalizeUrl(String url) {
    var trimmed = url.trim();
    if (trimmed.isEmpty) return trimmed;
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    return trimmed;
  }

  void _validateUrl(String value) {
    setState(() {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        _urlState = UrlValidationState.empty;
      } else if (_isValidUrl(trimmed)) {
        _urlState = UrlValidationState.ready;
      } else {
        _urlState = UrlValidationState.invalid;
      }
    });
  }

  bool _isValidUrl(String url) {
    final normalized = _normalizeUrl(url);
    final patterns = [
      RegExp(r'^https?://(www\.)?(youtube\.com|youtu\.be)'),
      RegExp(r'^https?://(www\.)?instagram\.com'),
      RegExp(r'^https?://(www\.)?facebook\.com'),
      RegExp(r'^https?://(www\.)?vimeo\.com'),
      RegExp(r'^https?://(www\.)?dailymotion\.com'),
      RegExp(r'\.m3u8'),
      RegExp(r'\.mp4'),
      RegExp(r'^https?://'),
    ];
    return patterns.any((p) => p.hasMatch(normalized));
  }

  List<VideoItem> get _filteredVideos {
    var videos = widget.recentVideos;
    if (_currentSection == HomeSection.localStorage) {
      return videos
          .where((v) => v.sourceType == VideoSourceType.local)
          .toList();
    } else {
      return videos
          .where((v) => v.sourceType != VideoSourceType.local)
          .toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredContinue = widget.continueWatching.where((v) {
      if (_currentSection == HomeSection.localStorage) {
        return v.sourceType == VideoSourceType.local;
      } else {
        return v.sourceType != VideoSourceType.local;
      }
    }).toList();

    return DesktopShell(
      selectedIndex: 0,
      onNavigate: widget.onNavigate,
      showDefaultHeader: false,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _HomeHeader(),
                  const SizedBox(height: 24),
                  _HomeSectionSelector(
                    selectedSection: _currentSection,
                    onChanged: (section) {
                      setState(() {
                        _currentSection = section;
                      });
                    },
                  ),
                  const SizedBox(height: 24),
                  if (_currentSection == HomeSection.localStorage)
                    SizedBox(
                      height: 620,
                      child: LocalLibraryPanel(
                        scanService: widget.scanService,
                        thumbnailService: widget.thumbnailService,
                        onVideoSelected: (entry) {
                          widget.onVideoSelected?.call(
                            VideoItem.fromLocalEntry(entry),
                          );
                        },
                      ),
                    )
                  else
                    _OnlineVideoSection(
                      urlController: _urlController,
                      urlState: _urlState,
                      onUrlChanged: _validateUrl,
                      onPlayUrl: () {
                        if (_urlState == UrlValidationState.ready) {
                          final url = _normalizeUrl(_urlController.text);
                          // Derive display name from URL
                          final uri = Uri.tryParse(url);
                          String displayName = 'Online Video';
                          if (uri != null) {
                            displayName = uri.host;
                            if (uri.pathSegments.isNotEmpty) {
                              displayName +=
                                  ' - ${uri.pathSegments.last}';
                            }
                          }
                          VideoSourceType sourceType = VideoSourceType.network;
                          if (url.contains('youtube.com') || url.contains('youtu.be')) {
                            sourceType = VideoSourceType.youtube;
                          } else if (url.contains('instagram.com')) {
                            sourceType = VideoSourceType.instagram;
                          } else if (url.contains('facebook.com')) {
                            sourceType = VideoSourceType.facebook;
                          } else if (url.contains('vimeo.com')) {
                            sourceType = VideoSourceType.vimeo;
                          } else if (url.contains('dailymotion.com')) {
                            sourceType = VideoSourceType.dailymotion;
                          } else if (url.contains('.m3u8')) {
                            sourceType = VideoSourceType.hls;
                          }
                          final video = VideoItem(
                            id: 'url_${url.hashCode}',
                            displayName: displayName,
                            sourceType: sourceType,
                            filePath: url,
                          );
                          widget.onVideoSelected?.call(video);
                        }
                      },
                      onAddToWatchLater: () {
                        if (_urlState == UrlValidationState.ready) {
                          final url = _normalizeUrl(_urlController.text);
                          final uri = Uri.tryParse(url);
                          String displayName = 'Online Video';
                          if (uri != null) {
                            displayName = uri.host;
                            if (uri.pathSegments.isNotEmpty) {
                              displayName +=
                                  ' - ${uri.pathSegments.last}';
                            }
                          }
                          VideoSourceType sourceType = VideoSourceType.network;
                          if (url.contains('youtube.com') || url.contains('youtu.be')) {
                            sourceType = VideoSourceType.youtube;
                          } else if (url.contains('instagram.com')) {
                            sourceType = VideoSourceType.instagram;
                          } else if (url.contains('facebook.com')) {
                            sourceType = VideoSourceType.facebook;
                          } else if (url.contains('vimeo.com')) {
                            sourceType = VideoSourceType.vimeo;
                          } else if (url.contains('dailymotion.com')) {
                            sourceType = VideoSourceType.dailymotion;
                          } else if (url.contains('.m3u8')) {
                            sourceType = VideoSourceType.hls;
                          }
                          final video = VideoItem(
                            id: 'url_${url.hashCode}',
                            displayName: displayName,
                            sourceType: sourceType,
                            filePath: url,
                          );
                          widget.onAddToWatchLater?.call(video);
                          showAppSnackBar(context, 'Added to Watch Later');
                        }
                      },
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          if (filteredContinue.isNotEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SectionHeader(
                      title: 'Continue Watching',
                      subtitle: 'Pick up where you left off',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 390,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: filteredContinue.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 16),
                        itemBuilder: (context, index) {
                          return _ContinueWatchingCard(
                            video: filteredContinue[index],
                            thumbnailService: widget.thumbnailService,
                            onPlay: (resume) {
                              if (resume) {
                                final resumeVideo = VideoItem(
                                  id: filteredContinue[index].id,
                                  displayName: filteredContinue[index].displayName,
                                  sourceType: filteredContinue[index].sourceType,
                                  filePath: filteredContinue[index].filePath,
                                  fileName: filteredContinue[index].fileName,
                                  duration: filteredContinue[index].duration,
                                  durationSeconds: filteredContinue[index].durationSeconds,
                                  resolution: filteredContinue[index].resolution,
                                  fileSizeBytes: filteredContinue[index].fileSizeBytes,
                                  format: filteredContinue[index].format,
                                  thumbnailPath: filteredContinue[index].thumbnailPath,
                                  progress: filteredContinue[index].progress,
                                  lastWatched: DateTime.now(),
                                  lastPlayed: filteredContinue[index].lastPlayed,
                                  addedDate: filteredContinue[index].addedDate,
                                  lastModified: filteredContinue[index].lastModified,
                                  sourceDrive: filteredContinue[index].sourceDrive,
                                  forceResume: true,
                                );
                                widget.onVideoSelected?.call(resumeVideo);
                              } else {
                                final startOverVideo = VideoItem(
                                  id: filteredContinue[index].id,
                                  displayName: filteredContinue[index].displayName,
                                  sourceType: filteredContinue[index].sourceType,
                                  filePath: filteredContinue[index].filePath,
                                  fileName: filteredContinue[index].fileName,
                                  duration: filteredContinue[index].duration,
                                  durationSeconds: filteredContinue[index].durationSeconds,
                                  resolution: filteredContinue[index].resolution,
                                  fileSizeBytes: filteredContinue[index].fileSizeBytes,
                                  format: filteredContinue[index].format,
                                  thumbnailPath: filteredContinue[index].thumbnailPath,
                                  progress: 0.0,
                                  lastWatched: DateTime.now(),
                                  lastPlayed: filteredContinue[index].lastPlayed,
                                  addedDate: filteredContinue[index].addedDate,
                                  lastModified: filteredContinue[index].lastModified,
                                  sourceDrive: filteredContinue[index].sourceDrive,
                                  forceStartOver: true,
                                );
                                widget.onVideoSelected?.call(startOverVideo);
                              }
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    title: 'Recent Videos',
                    subtitle: _filteredVideos.isEmpty
                        ? 'Recent videos appear after library scanning'
                        : '${_filteredVideos.length} videos in library',
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(32, 0, 32, 48),
            sliver: _RecentVideosGrid(
              videos: _filteredVideos,
              thumbnailService: widget.thumbnailService,
              onVideoSelected: widget.onVideoSelected,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Video Player',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Manage Local and Online Videos',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}


class _OnlineVideoSection extends StatelessWidget {
  const _OnlineVideoSection({
    required this.urlController,
    required this.urlState,
    required this.onUrlChanged,
    required this.onPlayUrl,
    required this.onAddToWatchLater,
  });

  final TextEditingController urlController;
  final UrlValidationState urlState;
  final ValueChanged<String> onUrlChanged;
  final VoidCallback onPlayUrl;
  final VoidCallback onAddToWatchLater;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Color? borderColor;
    String helperText;
    IconData? suffixIcon;
    Color? suffixColor;

    switch (urlState) {
      case UrlValidationState.empty:
        helperText =
            'Supports YouTube, Instagram, Facebook';
      case UrlValidationState.invalid:
        borderColor = theme.colorScheme.error;
        helperText = 'Invalid URL — please enter a supported video link';
        suffixIcon = Icons.error_outline;
        suffixColor = theme.colorScheme.error;
      case UrlValidationState.loading:
        helperText = 'Validating URL...';
        suffixIcon = Icons.hourglass_empty;
        suffixColor = kPrimaryColor;
      case UrlValidationState.ready:
        borderColor = Colors.green;
        helperText = 'URL is valid and ready to play';
        suffixIcon = Icons.check_circle_outline;
        suffixColor = Colors.green;
    }

    return DesktopCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.link, color: kPrimaryColor),
              const SizedBox(width: 10),
              Text(
                'Online Video',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: urlController,
                  onChanged: onUrlChanged,
                  decoration: InputDecoration(
                    hintText: 'Paste Video URL',
                    filled: true,
                    fillColor: theme.colorScheme.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: borderColor ??
                            theme.dividerColor.withValues(alpha: 0.5),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: borderColor ?? kPrimaryColor,
                        width: 2,
                      ),
                    ),
                    suffixIcon: urlState == UrlValidationState.loading
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : suffixIcon != null
                            ? Icon(suffixIcon, color: suffixColor)
                            : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              FilledButton.icon(
                onPressed:
                    urlState == UrlValidationState.ready ? onPlayUrl : null,
                icon: const Icon(Icons.play_arrow),
                label: const Text('Play'),
                style: FilledButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: urlState == UrlValidationState.ready
                    ? onAddToWatchLater
                    : null,
                icon: const Icon(Icons.watch_later_outlined),
                label: const Text('Add to Watch Later'),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            helperText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: urlState == UrlValidationState.invalid
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeSectionSelector extends StatelessWidget {
  const _HomeSectionSelector({
    required this.selectedSection,
    required this.onChanged,
  });

  final HomeSection selectedSection;
  final ValueChanged<HomeSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SelectorButton(
            icon: Icons.folder_copy_outlined,
            activeIcon: Icons.folder_copy,
            label: 'Local Storage',
            selected: selectedSection == HomeSection.localStorage,
            onTap: () => onChanged(HomeSection.localStorage),
          ),
          const SizedBox(width: 8),
          _SelectorButton(
            icon: Icons.link,
            activeIcon: Icons.link,
            label: 'Online URL',
            selected: selectedSection == HomeSection.onlineUrl,
            onTap: () => onChanged(HomeSection.onlineUrl),
          ),
        ],
      ),
    );
  }
}

class _SelectorButton extends StatefulWidget {
  const _SelectorButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SelectorButton> createState() => _SelectorButtonState();
}

class _SelectorButtonState extends State<_SelectorButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = widget.selected;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected
              ? kPrimaryColor
              : _hovered
                  ? theme.colorScheme.onSurface.withValues(alpha: 0.08)
                  : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: kPrimaryColor.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 12,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    selected ? widget.activeIcon : widget.icon,
                    color: selected ? Colors.white : theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : theme.colorScheme.onSurface,
                    ),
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

class _RecentVideosGrid extends StatelessWidget {
  const _RecentVideosGrid({
    required this.videos,
    this.thumbnailService,
    this.onVideoSelected,
  });

  final List<VideoItem> videos;
  final ThumbnailService? thumbnailService;
  final ValueChanged<VideoItem>? onVideoSelected;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        if (videos.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyStateView(
              title: 'No Recent Videos',
              subtitle:
                  'Scan your drives or import files to populate this section.',
              icon: Icons.video_library_outlined,
            ),
          );
        }

        final width = constraints.crossAxisExtent;
        final crossAxisCount = width > 1400
            ? 4
            : width > 1000
                ? 3
                : width > 600
                    ? 2
                    : 1;

        return SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 20,
            crossAxisSpacing: 20,
            childAspectRatio: 0.62,
          ),
          delegate: SliverChildBuilderDelegate(
            (context, index) => _RecentVideoCard(
              video: videos[index],
              thumbnailService: thumbnailService,
              onPlay: () => onVideoSelected?.call(videos[index]),
            ),
            childCount: videos.length,
          ),
        );
      },
    );
  }
}

class _RecentVideoCard extends StatefulWidget {
  const _RecentVideoCard({
    required this.video,
    this.thumbnailService,
    this.onPlay,
  });

  final VideoItem video;
  final ThumbnailService? thumbnailService;
  final VoidCallback? onPlay;

  @override
  State<_RecentVideoCard> createState() => _RecentVideoCardState();
}

class _RecentVideoCardState extends State<_RecentVideoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final video = widget.video;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        transform: Matrix4.identity()..scale(_hovered ? 1.02 : 1.0),
        transformAlignment: Alignment.center,
        child: Material(
          color:
              theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                children: [
                  VideoFilePreview(
                    fileName: video.fileName,
                    thumbnailPath: video.thumbnailPath,
                    videoPath: video.filePath,
                    thumbnailService: widget.thumbnailService,
                    duration: video.duration,
                    showPlayOverlay: _hovered,
                  ),
                  if (_hovered)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: Center(
                          child: VideoCardActions(
                            actions: [
                              VideoAction(
                                icon: Icons.play_arrow,
                                label: 'Play',
                                isPrimary: true,
                                onPressed: widget.onPlay ?? () {},
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (video.sourceType == VideoSourceType.local) ...[
                        if (video.duration != null)
                          _MetadataRow(
                            icon: Icons.schedule_outlined,
                            text: video.duration!,
                            theme: theme,
                          ),
                        if (video.resolution != null)
                          _MetadataRow(
                            icon: Icons.aspect_ratio_outlined,
                            text: video.resolution!,
                            theme: theme,
                          ),
                        if (video.fileSizeBytes != null)
                          _MetadataRow(
                            icon: Icons.sd_storage_outlined,
                            text: formatBytes(video.fileSizeBytes!),
                            theme: theme,
                          ),
                        if (video.lastModified != null)
                          _MetadataRow(
                            icon: Icons.calendar_today_outlined,
                            text: formatLastModified(video.lastModified!),
                            theme: theme,
                          ),
                        const Spacer(),
                        if (video.sourceDrive != null)
                          Row(
                            children: [
                              Icon(
                                Icons.storage_outlined,
                                size: 12,
                                color: kPrimaryColor.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Drive ${video.sourceDrive}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: kPrimaryColor.withValues(alpha: 0.8),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          )
                        else
                          SourceBadge(sourceType: video.sourceType),
                      ] else ...[
                        const Spacer(),
                        Row(
                          children: [
                            SourceBadge(sourceType: video.sourceType),
                            const Spacer(),
                            if (video.resolution != null)
                              Text(
                                video.resolution!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContinueWatchingCard extends StatefulWidget {
  const _ContinueWatchingCard({
    required this.video,
    this.thumbnailService,
    this.onPlay,
  });

  final VideoItem video;
  final ThumbnailService? thumbnailService;
  final ValueChanged<bool>? onPlay;

  @override
  State<_ContinueWatchingCard> createState() => _ContinueWatchingCardState();
}

class _ContinueWatchingCardState extends State<_ContinueWatchingCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final video = widget.video;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 260,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _hovered
                ? kPrimaryColor.withValues(alpha: 0.4)
                : theme.dividerColor.withValues(alpha: 0.3),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            VideoFilePreview(
              fileName: video.fileName,
              thumbnailPath: video.thumbnailPath,
              videoPath: video.filePath,
              thumbnailService: widget.thumbnailService,
              progress: video.progress,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      video.displayName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (video.sourceType == VideoSourceType.local) ...[
                      if (video.duration != null || video.fileSizeBytes != null || video.resolution != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            [
                              if (video.duration != null) video.duration!,
                              if (video.fileSizeBytes != null) formatBytes(video.fileSizeBytes!),
                              if (video.resolution != null) video.resolution!,
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      if (video.lastModified != null || video.sourceDrive != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            [
                              if (video.lastModified != null) formatLastModified(video.lastModified!),
                              if (video.sourceDrive != null) 'Drive ${video.sourceDrive}',
                            ].join(' • '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ] else ...[
                      if (video.lastWatched != null)
                        Text(
                          'Watched ${formatRelativeDate(video.lastWatched!)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      const Spacer(),
                      SourceBadge(sourceType: video.sourceType),
                    ],
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () async {
                        final resume = await showResumeDialog(
                          context,
                          message: 'Resume from last position?',
                        );
                        if (resume != null) widget.onPlay?.call(resume);
                      },
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text('Continue Watching'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({
    required this.icon,
    required this.text,
    required this.theme,
  });

  final IconData icon;
  final String text;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        children: [
          Icon(
            icon,
            size: 12,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.6),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
