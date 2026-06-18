import 'package:flutter/material.dart';

/// Primary brand color for the application.
const Color kPrimaryColor = Color(0xFF2563EB);

/// Sidebar width when expanded.
const double kSidebarWidth = 280;

/// Breakpoints for responsive desktop layout.
const double kBreakpointCompact = 800;
const double kBreakpointMedium = 1200;

/// Default page size for lazy-loaded folder and video lists.
const int kLibraryPageSize = 100;

/// Supported local video file extensions.
const List<String> kSupportedFormats = [
  'mp4',
  'mkv',
  'avi',
  'mov',
  'webm',
  'flv',
  'wmv',
];

enum VideoSourceType {
  local,
  network,
  youtube,
  instagram,
  facebook,
  vimeo,
  dailymotion,
  hls,
}

extension VideoSourceTypeLabel on VideoSourceType {
  String get label {
    switch (this) {
      case VideoSourceType.local:
        return 'Local';
      case VideoSourceType.network:
        return 'Network';
      case VideoSourceType.youtube:
        return 'YouTube';
      case VideoSourceType.instagram:
        return 'Instagram';
      case VideoSourceType.facebook:
        return 'Facebook';
      case VideoSourceType.vimeo:
        return 'Vimeo';
      case VideoSourceType.dailymotion:
        return 'Dailymotion';
      case VideoSourceType.hls:
        return 'HLS Stream';
    }
  }

  IconData get icon {
    switch (this) {
      case VideoSourceType.local:
        return Icons.folder_outlined;
      case VideoSourceType.network:
        return Icons.wifi_outlined;
      case VideoSourceType.youtube:
        return Icons.play_circle_outline;
      case VideoSourceType.instagram:
        return Icons.camera_alt_outlined;
      case VideoSourceType.facebook:
        return Icons.facebook_outlined;
      case VideoSourceType.vimeo:
        return Icons.video_library_outlined;
      case VideoSourceType.dailymotion:
        return Icons.movie_outlined;
      case VideoSourceType.hls:
        return Icons.stream_outlined;
    }
  }
}

enum UrlValidationState { empty, invalid, loading, ready }

enum HomeCategory {
  all,
  local,
  network,
  youtube,
  instagram,
  favorites,
  watchLater,
}

extension HomeCategoryLabel on HomeCategory {
  String get label {
    switch (this) {
      case HomeCategory.all:
        return 'All';
      case HomeCategory.local:
        return 'Local';
      case HomeCategory.network:
        return 'Network';
      case HomeCategory.youtube:
        return 'YouTube';
      case HomeCategory.instagram:
        return 'Instagram';
      case HomeCategory.favorites:
        return 'Favorites';
      case HomeCategory.watchLater:
        return 'Watch Later';
    }
  }
}

enum SortOption { recentlyAdded, name, duration, resolution }

extension SortOptionLabel on SortOption {
  String get label {
    switch (this) {
      case SortOption.recentlyAdded:
        return 'Recently Added';
      case SortOption.name:
        return 'Name';
      case SortOption.duration:
        return 'Duration';
      case SortOption.resolution:
        return 'Resolution';
    }
  }
}

enum TimeFilter { today, thisWeek, thisMonth, allTime }

extension TimeFilterLabel on TimeFilter {
  String get label {
    switch (this) {
      case TimeFilter.today:
        return 'Today';
      case TimeFilter.thisWeek:
        return 'This Week';
      case TimeFilter.thisMonth:
        return 'This Month';
      case TimeFilter.allTime:
        return 'All Time';
    }
  }
}

enum AppThemeMode { system, light, dark }

extension AppThemeModeLabel on AppThemeMode {
  String get label {
    switch (this) {
      case AppThemeMode.system:
        return 'System Theme';
      case AppThemeMode.light:
        return 'Light Theme';
      case AppThemeMode.dark:
        return 'Dark Theme';
    }
  }
}

enum StorageNodeKind { drive, folder, loadMore }

/// Aggregated statistics emitted by the local video scanning service.
class LibraryScanStats {
  const LibraryScanStats({
    required this.totalDrives,
    required this.totalFolders,
    required this.totalVideos,
    required this.storageUsedBytes,
    this.lastScanTime,
    this.isScanning = false,
  });

  const LibraryScanStats.empty()
      : totalDrives = 0,
        totalFolders = 0,
        totalVideos = 0,
        storageUsedBytes = 0,
        lastScanTime = null,
        isScanning = false;

  final int totalDrives;
  final int totalFolders;
  final int totalVideos;
  final int storageUsedBytes;
  final DateTime? lastScanTime;
  final bool isScanning;

  String get storageUsedFormatted => formatBytes(storageUsedBytes);

  String get lastScanTimeFormatted {
    if (lastScanTime == null) return 'Never';
    return formatRelativeDate(lastScanTime!);
  }
}

/// A storage drive discovered by the scanning service.
class StorageDrive {
  const StorageDrive({
    required this.id,
    required this.name,
    required this.rootPath,
    this.isExternal = false,
    this.hasChildren = true,
    this.totalBytes,
    this.usedBytes,
  });

  final String id;
  final String name;
  final String rootPath;
  final bool isExternal;
  final bool hasChildren;
  final int? totalBytes;
  final int? usedBytes;
}

/// A folder node in the storage tree. Children are loaded lazily.
class StorageFolderNode {
  const StorageFolderNode({
    required this.id,
    required this.name,
    required this.path,
    required this.driveId,
    this.parentId,
    this.hasChildren = true,
    this.childFolderCount,
    this.videoCount,
  });

  final String id;
  final String name;
  final String path;
  final String driveId;
  final String? parentId;
  final bool hasChildren;
  final int? childFolderCount;
  final int? videoCount;
}

/// A video file indexed by the scanning service.
class LocalVideoEntry {
  const LocalVideoEntry({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.folderId,
    this.fileSizeBytes,
    this.duration,
    this.durationSeconds,
    this.resolution,
    this.format,
    this.thumbnailPath,
    this.lastModified,
  });

  final String id;
  final String fileName;
  final String filePath;
  final String folderId;
  final int? fileSizeBytes;
  final String? duration;
  final int? durationSeconds;
  final String? resolution;
  final String? format;
  final String? thumbnailPath;
  final DateTime? lastModified;

  String get displayName {
    final dot = fileName.lastIndexOf('.');
    if (dot <= 0) return fileName;
    return fileName.substring(0, dot);
  }
}

/// Paginated result set for lazy loading large libraries.
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.totalCount,
    required this.offset,
    required this.hasMore,
  });

  const PagedResult.empty()
      : items = const [],
        totalCount = 0,
        offset = 0,
        hasMore = false;

  final List<T> items;
  final int totalCount;
  final int offset;
  final bool hasMore;
}

/// Unified video item for playback and list screens (local or online sources).
class VideoItem {
  const VideoItem({
    required this.id,
    required this.displayName,
    required this.sourceType,
    this.filePath,
    this.fileName,
    this.duration,
    this.durationSeconds,
    this.resolution,
    this.fileSizeBytes,
    this.format,
    this.thumbnailPath,
    this.progress = 0.0,
    this.lastWatched,
    this.lastPlayed,
    this.addedDate,
    this.lastModified,
    this.sourceDrive,
    this.forceResume = false,
    this.forceStartOver = false,
  });

  factory VideoItem.fromLocalEntry(LocalVideoEntry entry) {
    return VideoItem(
      id: entry.id,
      displayName: entry.displayName,
      sourceType: VideoSourceType.local,
      filePath: entry.filePath,
      fileName: entry.fileName,
      duration: entry.duration,
      durationSeconds: entry.durationSeconds,
      resolution: entry.resolution,
      fileSizeBytes: entry.fileSizeBytes,
      format: entry.format,
      thumbnailPath: entry.thumbnailPath,
      lastModified: entry.lastModified,
      sourceDrive: extractDriveLetter(entry.filePath),
    );
  }

  final String id;
  final String displayName;
  final VideoSourceType sourceType;
  final String? filePath;
  final String? fileName;
  final String? duration;
  final int? durationSeconds;
  final String? resolution;
  final int? fileSizeBytes;
  final String? format;
  final String? thumbnailPath;
  final double progress;
  final DateTime? lastWatched;
  final DateTime? lastPlayed;
  final DateTime? addedDate;
  final DateTime? lastModified;
  final String? sourceDrive;
  final bool forceResume;
  final bool forceStartOver;

  String get title => displayName;

  String? get fileSize =>
      fileSizeBytes != null ? formatBytes(fileSizeBytes!) : null;
}

/// Contract consumed by the local library UI. Implemented by the scanning service.
abstract class LocalVideoScanService {
  Stream<LibraryScanStats> get statsStream;
  LibraryScanStats get currentStats;

  Future<List<StorageDrive>> getDrives();

  Future<PagedResult<StorageFolderNode>> getFolderChildren(
    String folderId, {
    int offset = 0,
    int limit = kLibraryPageSize,
  });

  Future<PagedResult<LocalVideoEntry>> getVideosInFolder(
    String folderId, {
    int offset = 0,
    int limit = kLibraryPageSize,
  });

  /// Return all indexed videos across all scanned folders, paginated.
  Future<PagedResult<LocalVideoEntry>> getAllVideos({
    int offset = 0,
    int limit = kLibraryPageSize,
    String? driveFilter,
  });

  Future<PagedResult<LocalVideoEntry>> searchVideos(
    String query, {
    int offset = 0,
    int limit = kLibraryPageSize,
    String? driveFilter,
  });

  Future<void> scanAllDrives();

  /// Scan only common user media folders (Videos, Downloads, etc.).
  Future<void> scanDefaultLocations();

  Future<void> scanFolder(String folderPath);

  Future<void> refreshScan();
}

/// Empty implementation for UI development until the scanning service is wired.
class UnconfiguredLocalVideoScanService implements LocalVideoScanService {
  const UnconfiguredLocalVideoScanService();

  @override
  Stream<LibraryScanStats> get statsStream =>
      Stream.value(const LibraryScanStats.empty());

  @override
  LibraryScanStats get currentStats => const LibraryScanStats.empty();

  @override
  Future<List<StorageDrive>> getDrives() async => const [];

  @override
  Future<PagedResult<StorageFolderNode>> getFolderChildren(
    String folderId, {
    int offset = 0,
    int limit = kLibraryPageSize,
  }) async =>
      const PagedResult.empty();

  @override
  Future<PagedResult<LocalVideoEntry>> getVideosInFolder(
    String folderId, {
    int offset = 0,
    int limit = kLibraryPageSize,
  }) async =>
      const PagedResult.empty();

  @override
  Future<PagedResult<LocalVideoEntry>> getAllVideos({
    int offset = 0,
    int limit = kLibraryPageSize,
    String? driveFilter,
  }) async =>
      const PagedResult.empty();

  @override
  Future<PagedResult<LocalVideoEntry>> searchVideos(
    String query, {
    int offset = 0,
    int limit = kLibraryPageSize,
    String? driveFilter,
  }) async =>
      const PagedResult.empty();

  @override
  Future<void> scanAllDrives() async {}

  @override
  Future<void> scanDefaultLocations() async {}

  @override
  Future<void> scanFolder(String folderPath) async {}

  @override
  Future<void> refreshScan() async {}
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const units = ['B', 'KB', 'MB', 'GB', 'TB'];
  var value = bytes.toDouble();
  var unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex++;
  }
  return '${value.toStringAsFixed(unitIndex == 0 ? 0 : 1)} ${units[unitIndex]}';
}

String formatRelativeDate(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);

  if (diff.inHours < 24 && now.day == date.day) {
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min ago';
    }
    return '${diff.inHours} hours ago';
  }
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays} days ago';
  return '${date.month}/${date.day}/${date.year}';
}

String formatAddedDate(DateTime date) {
  return '${date.month}/${date.day}/${date.year}';
}

String formatScanTimestamp(DateTime date) {
  final now = DateTime.now();
  if (now.difference(date).inHours < 24 && now.day == date.day) {
    final hour = date.hour > 12 ? date.hour - 12 : (date.hour == 0 ? 12 : date.hour);
    final period = date.hour >= 12 ? 'PM' : 'AM';
    final minute = date.minute.toString().padLeft(2, '0');
    return 'Today at $hour:$minute $period';
  }
  return formatRelativeDate(date);
}

IconData iconForVideoExtension(String? fileName) {
  if (fileName == null) return Icons.video_file_outlined;
  final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
  switch (ext) {
    case 'mp4':
    case 'm4v':
      return Icons.movie_outlined;
    case 'mkv':
    case 'avi':
    case 'wmv':
    case 'flv':
      return Icons.video_file_outlined;
    case 'webm':
      return Icons.stream_outlined;
    default:
      return Icons.video_file_outlined;
  }
}

/// Extracts the drive letter from a file path (e.g. "D:" from "D:\Videos\...").
String? extractDriveLetter(String path) {
  if (path.length >= 2 && path[1] == ':') {
    return '${path[0].toUpperCase()}:';
  }
  // Unix-style paths: return the root or mount point
  if (path.startsWith('/Volumes/')) {
    final parts = path.split('/');
    if (parts.length >= 3) return parts[2];
  }
  if (path.startsWith('/media/') || path.startsWith('/mnt/')) {
    final parts = path.split('/');
    if (parts.length >= 3) return parts[2];
  }
  return null;
}

/// Formats a [DateTime] as a short date/time string for card display.
String formatLastModified(DateTime date) {
  final now = DateTime.now();
  final diff = now.difference(date);
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24 && now.day == date.day) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return 'Yesterday';
  if (diff.inDays < 7) return '${diff.inDays}d ago';
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$month/$day/${date.year}';
}
