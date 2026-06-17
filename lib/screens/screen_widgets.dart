import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/thumbnail_service.dart';
import 'screen_shared.dart';

/// Desktop application shell with header bar and collapsible sidebar navigation.
class DesktopShell extends StatefulWidget {
  const DesktopShell({
    super.key,
    required this.selectedIndex,
    required this.onNavigate,
    required this.child,
    this.headerActions,
    this.showDefaultHeader = true,
  });

  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final Widget child;
  final List<Widget>? headerActions;
  final bool showDefaultHeader;

  @override
  State<DesktopShell> createState() => _DesktopShellState();
}

class _DesktopShellState extends State<DesktopShell> {
  static const _navItems = [
    _NavItem(icon: Icons.home_outlined, activeIcon: Icons.home, label: 'Home'),
    _NavItem(
      icon: Icons.favorite_outline,
      activeIcon: Icons.favorite,
      label: 'Favorites',
    ),
    _NavItem(
      icon: Icons.history_outlined,
      activeIcon: Icons.history,
      label: 'History',
    ),
    _NavItem(
      icon: Icons.watch_later_outlined,
      activeIcon: Icons.watch_later,
      label: 'Watch Later',
    ),
    _NavItem(
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings,
      label: 'Settings',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          _HeaderBar(
            selectedIndex: widget.selectedIndex,
            onNavigate: widget.onNavigate,
            items: _navItems,
            actions: widget.headerActions,
            showDefault: widget.showDefaultHeader,
          ),
          Expanded(child: widget.child),
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

class _HeaderBar extends StatelessWidget {
  const _HeaderBar({
    required this.selectedIndex,
    required this.onNavigate,
    required this.items,
    this.actions,
    required this.showDefault,
  });

  final int selectedIndex;
  final ValueChanged<int> onNavigate;
  final List<_NavItem> items;
  final List<Widget>? actions;
  final bool showDefault;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.dividerColor.withValues(alpha: 0.5),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.play_circle_filled,
            color: kPrimaryColor,
            size: 32,
          ),
          const SizedBox(width: 12),
          Text(
            'Video Player',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontSize: 18,
            ),
          ),
          const SizedBox(width: 48),
          // Horizontal Navigation Tabs
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final isSelected = selectedIndex == index;
                  return _HorizontalTabItem(
                    item: item,
                    selected: isSelected,
                    onTap: () => onNavigate(index),
                  );
                }),
              ),
            ),
          ),
          if (actions != null) ...actions!,
        ],
      ),
    );
  }
}

class _HorizontalTabItem extends StatefulWidget {
  const _HorizontalTabItem({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_HorizontalTabItem> createState() => _HorizontalTabItemState();
}

class _HorizontalTabItemState extends State<_HorizontalTabItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = widget.selected;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            color: selected
                ? kPrimaryColor.withValues(alpha: 0.12)
                : _hovered
                    ? theme.colorScheme.onSurface.withValues(alpha: 0.06)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: selected
                ? Border.all(color: kPrimaryColor.withValues(alpha: 0.3))
                : Border.all(color: Colors.transparent),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      selected ? widget.item.activeIcon : widget.item.icon,
                      color: selected
                          ? kPrimaryColor
                          : theme.colorScheme.onSurfaceVariant,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.item.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected
                            ? kPrimaryColor
                            : theme.colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable desktop card container with soft shadow and rounded corners.
class DesktopCard extends StatelessWidget {
  const DesktopCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(24),
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
      elevation: 0,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: theme.dividerColor.withValues(alpha: 0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.15 : 0.05),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Neutral file preview for local videos. Uses scanner-provided thumbnails when
/// available, and asynchronously generates thumbnails via [ThumbnailService]
/// when a [videoPath] is provided but no [thumbnailPath] is available.
class VideoFilePreview extends StatefulWidget {
  const VideoFilePreview({
    super.key,
    this.fileName,
    this.thumbnailPath,
    this.videoPath,
    this.thumbnailService,
    this.aspectRatio = 16 / 9,
    this.size,
    this.duration,
    this.showPlayOverlay = false,
    this.progress,
  });

  final String? fileName;
  final String? thumbnailPath;
  final String? videoPath;
  final ThumbnailService? thumbnailService;
  final double aspectRatio;
  final double? size;
  final String? duration;
  final bool showPlayOverlay;
  final double? progress;

  @override
  State<VideoFilePreview> createState() => _VideoFilePreviewState();
}

class _VideoFilePreviewState extends State<VideoFilePreview> {
  String? _resolvedThumbnail;
  bool _loading = false;
  StreamSubscription<ThumbnailUpdate>? _subscription;

  @override
  void initState() {
    super.initState();
    _resolvedThumbnail = widget.thumbnailPath;
    _tryLoadThumbnail();
  }

  @override
  void didUpdateWidget(covariant VideoFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.thumbnailPath != widget.thumbnailPath ||
        oldWidget.videoPath != widget.videoPath) {
      _resolvedThumbnail = widget.thumbnailPath;
      _tryLoadThumbnail();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _tryLoadThumbnail() {
    // Already have a thumbnail path
    if (_resolvedThumbnail != null && _resolvedThumbnail!.isNotEmpty) {
      return;
    }

    // Need videoPath and thumbnailService to generate
    final service = widget.thumbnailService;
    final videoPath = widget.videoPath;
    if (service == null || videoPath == null || videoPath.isEmpty) return;

    setState(() => _loading = true);

    // Listen for updates from the service
    _subscription?.cancel();
    _subscription = service.updates.listen((update) {
      if (update.videoPath == videoPath && mounted) {
        setState(() {
          _resolvedThumbnail = update.thumbnailPath;
          _loading = false;
        });
        _subscription?.cancel();
      }
    });

    // Request the thumbnail
    service.getThumbnail(videoPath).then((path) {
      if (mounted && path != null) {
        setState(() {
          _resolvedThumbnail = path;
          _loading = false;
        });
        _subscription?.cancel();
      } else if (mounted) {
        setState(() => _loading = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = Stack(
      fit: StackFit.expand,
      children: [
        _PreviewBody(
          fileName: widget.fileName,
          thumbnailPath: _resolvedThumbnail,
          loading: _loading,
          theme: theme,
        ),
        if (widget.showPlayOverlay)
          Center(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 32),
            ),
          ),
        if (widget.progress != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: LinearProgressIndicator(
              value: widget.progress,
              minHeight: 4,
              backgroundColor: Colors.black26,
              color: kPrimaryColor,
            ),
          ),
        if (widget.duration != null)
          Positioned(
            right: 8,
            bottom: widget.progress != null ? 10 : 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.75),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                widget.duration!,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
    );

    if (widget.size != null) {
      return SizedBox(
        width: widget.size,
        height: widget.size! * (9 / 16),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: preview,
        ),
      );
    }

    return AspectRatio(aspectRatio: widget.aspectRatio, child: preview);
  }
}

class _PreviewBody extends StatelessWidget {
  const _PreviewBody({
    required this.fileName,
    required this.thumbnailPath,
    required this.loading,
    required this.theme,
  });

  final String? fileName;
  final String? thumbnailPath;
  final bool loading;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    // Show shimmer while loading
    if (loading) {
      return _ThumbnailShimmer(theme: theme);
    }

    if (thumbnailPath != null && thumbnailPath!.isNotEmpty) {
      if (thumbnailPath!.startsWith('http')) {
        return Image.network(
          thumbnailPath!,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) =>
              _FileIconFallback(fileName: fileName, theme: theme),
        );
      }

      final file = File(thumbnailPath!);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          cacheWidth: 640,
          errorBuilder: (_, __, ___) =>
              _FileIconFallback(fileName: fileName, theme: theme),
        );
      }
    }

    return _FileIconFallback(fileName: fileName, theme: theme);
  }
}

/// Shimmer/pulse animation shown while a thumbnail is being generated.
class _ThumbnailShimmer extends StatefulWidget {
  const _ThumbnailShimmer({required this.theme});

  final ThemeData theme;

  @override
  State<_ThumbnailShimmer> createState() => _ThumbnailShimmerState();
}

class _ThumbnailShimmerState extends State<_ThumbnailShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
    _animation = Tween<double>(begin: 0.3, end: 0.7).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          color: widget.theme.colorScheme.surfaceContainerHighest
              .withValues(alpha: _animation.value),
          child: Center(
            child: Icon(
              Icons.movie_creation_outlined,
              size: 32,
              color: widget.theme.colorScheme.onSurfaceVariant
                  .withValues(alpha: 0.3),
            ),
          ),
        );
      },
    );
  }
}

class _FileIconFallback extends StatelessWidget {
  const _FileIconFallback({
    required this.fileName,
    required this.theme,
  });

  final String? fileName;
  final ThemeData theme;

  String _extractExtension() {
    if (fileName == null) return '';
    final dot = fileName!.lastIndexOf('.');
    if (dot < 0 || dot == fileName!.length - 1) return '';
    return fileName!.substring(dot + 1).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final ext = _extractExtension();
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              iconForVideoExtension(fileName),
              size: 36,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.45),
            ),
            if (ext.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurfaceVariant
                      .withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  ext,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant
                        .withValues(alpha: 0.6),
                    letterSpacing: 0.8,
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

/// Hover-reveal action buttons for video cards.
class VideoCardActions extends StatelessWidget {
  const VideoCardActions({
    super.key,
    required this.actions,
  });

  final List<VideoAction> actions;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: actions.map((action) {
        return _ActionChip(
          icon: action.icon,
          label: action.label,
          onPressed: action.onPressed,
          isPrimary: action.isPrimary,
        );
      }).toList(),
    );
  }
}

class VideoAction {
  const VideoAction({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;
}

class _ActionChip extends StatefulWidget {
  const _ActionChip({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.isPrimary = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;

  @override
  State<_ActionChip> createState() => _ActionChipState();
}

class _ActionChipState extends State<_ActionChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.05 : 1.0,
        duration: const Duration(milliseconds: 150),
        child: Material(
          color: widget.isPrimary
              ? kPrimaryColor
              : Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            onTap: widget.onPressed,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.icon, size: 16, color: Colors.white),
                  const SizedBox(width: 4),
                  Text(
                    widget.label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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

/// Toolbar with search, sort, and filter for list screens.
class ScreenToolbar extends StatelessWidget {
  const ScreenToolbar({
    super.key,
    required this.searchHint,
    this.onSearchChanged,
    this.sortOptions,
    this.selectedSort,
    this.onSortChanged,
    this.filterChips,
    this.selectedFilter,
    this.onFilterChanged,
  });

  final String searchHint;
  final ValueChanged<String>? onSearchChanged;
  final List<String>? sortOptions;
  final String? selectedSort;
  final ValueChanged<String>? onSortChanged;
  final List<String>? filterChips;
  final String? selectedFilter;
  final ValueChanged<String>? onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: TextField(
            onChanged: onSearchChanged,
            decoration: InputDecoration(
              hintText: searchHint,
              prefixIcon: const Icon(Icons.search, size: 20),
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.5),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            ),
          ),
        ),
        const SizedBox(width: 16),
        if (sortOptions != null && selectedSort != null)
          _ToolbarDropdown(
            label: 'Sort',
            icon: Icons.sort,
            value: selectedSort!,
            options: sortOptions!,
            onChanged: onSortChanged,
          ),
        if (filterChips != null) ...[
          const SizedBox(width: 12),
          _ToolbarDropdown(
            label: 'Filter',
            icon: Icons.filter_list,
            value: selectedFilter ?? filterChips!.first,
            options: filterChips!,
            onChanged: onFilterChanged,
          ),
        ],
      ],
    );
  }
}

class _ToolbarDropdown extends StatelessWidget {
  const _ToolbarDropdown({
    required this.label,
    required this.icon,
    required this.value,
    required this.options,
    this.onChanged,
  });

  final String label;
  final IconData icon;
  final String value;
  final List<String> options;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: label,
      onSelected: onChanged,
      itemBuilder: (context) => options
          .map(
            (option) => PopupMenuItem(
              value: option,
              child: Row(
                children: [
                  if (option == value)
                    Icon(Icons.check, size: 18, color: kPrimaryColor)
                  else
                    const SizedBox(width: 18),
                  const SizedBox(width: 8),
                  Text(option),
                ],
              ),
            ),
          )
          .toList(),
      child: OutlinedButton.icon(
        onPressed: null,
        icon: Icon(icon, size: 18),
        label: Text(value),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }
}

/// Empty state placeholder for list screens.
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.title,
    this.subtitle,
    this.icon = Icons.video_library_outlined,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.5),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 64,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 8),
            Text(
              subtitle!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Resume playback confirmation dialog.
Future<bool?> showResumeDialog(
  BuildContext context, {
  required String message,
  bool showCancel = false,
}) {
  return showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text('Resume Playback'),
      content: Text(message),
      actions: [
        if (showCancel)
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Start Over'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Resume'),
        ),
      ],
    ),
  );
}

/// Source type badge chip.
class SourceBadge extends StatelessWidget {
  const SourceBadge({super.key, required this.sourceType});

  final VideoSourceType sourceType;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: kPrimaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(sourceType.icon, size: 12, color: kPrimaryColor),
          const SizedBox(width: 4),
          Text(
            sourceType.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: kPrimaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Section title with optional trailing action.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    subtitle!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Snackbar helper for UI actions.
void showAppSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(seconds: 2),
    ),
  );
}

/// Context menu wrapper for desktop right-click interactions.
class DesktopContextMenu extends StatelessWidget {
  const DesktopContextMenu({
    super.key,
    required this.child,
    required this.menuItems,
  });

  final Widget child;
  final List<PopupMenuEntry<String>> menuItems;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onSecondaryTapDown: (details) async {
        final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
        final position = RelativeRect.fromRect(
          details.globalPosition & const Size(0, 0),
          Offset.zero & overlay.size,
        );
        await showMenu<String>(
          context: context,
          position: position,
          items: menuItems,
        );
      },
      child: child,
    );
  }
}

/// Keyboard shortcut display panel.
class KeyboardShortcutsPanel extends StatelessWidget {
  const KeyboardShortcutsPanel({super.key});

  static const _shortcuts = [
    ('Space', 'Play/Pause'),
    ('←', 'Backward'),
    ('→', 'Forward'),
    ('↑', 'Volume Up'),
    ('↓', 'Volume Down'),
    ('F', 'Fullscreen'),
    ('M', 'Mute'),
    ('Esc', 'Exit Fullscreen'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DesktopCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.keyboard_outlined,
                  size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                'Keyboard Shortcuts',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: _shortcuts.map((shortcut) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.dividerColor.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      shortcut.$1,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    shortcut.$2,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
