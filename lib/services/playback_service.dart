import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../screens/screen_shared.dart';

class PlaybackPositionService {
  Future<File> get _historyFile async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/playback_history.json');
  }

  Future<List<VideoItem>> loadHistory() async {
    try {
      final file = await _historyFile;
      if (file.existsSync()) {
        final content = await file.readAsString();
        final list = jsonDecode(content) as List<dynamic>;
        return list.map((item) {
          final map = item as Map<String, dynamic>;
          
          VideoSourceType parseSourceType(String? val) {
            if (val == null) return VideoSourceType.local;
            return VideoSourceType.values.firstWhere(
              (e) => e.toString() == val,
              orElse: () => VideoSourceType.local,
            );
          }

          DateTime? parseDate(String? val) =>
              val != null ? DateTime.tryParse(val) : null;

          return VideoItem(
            id: map['id'] ?? '',
            displayName: map['displayName'] ?? '',
            sourceType: parseSourceType(map['sourceType']),
            filePath: map['filePath'],
            fileName: map['fileName'],
            duration: map['duration'],
            durationSeconds: map['durationSeconds'],
            resolution: map['resolution'],
            fileSizeBytes: map['fileSizeBytes'],
            format: map['format'],
            thumbnailPath: map['thumbnailPath'],
            progress: (map['progress'] as num?)?.toDouble() ?? 0.0,
            lastWatched: parseDate(map['lastWatched']),
            lastPlayed: parseDate(map['lastPlayed']),
            addedDate: parseDate(map['addedDate']),
            lastModified: parseDate(map['lastModified']),
            sourceDrive: map['sourceDrive'],
          );
        }).toList();
      }
    } catch (_) {
      // Ignore load errors
    }
    return [];
  }

  Future<void> saveHistory(List<VideoItem> history) async {
    try {
      final file = await _historyFile;
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }

      final list = history.map((item) {
        return {
          'id': item.id,
          'displayName': item.displayName,
          'sourceType': item.sourceType.toString(),
          'filePath': item.filePath,
          'fileName': item.fileName,
          'duration': item.duration,
          'durationSeconds': item.durationSeconds,
          'resolution': item.resolution,
          'fileSizeBytes': item.fileSizeBytes,
          'format': item.format,
          'thumbnailPath': item.thumbnailPath,
          'progress': item.progress,
          'lastWatched': item.lastWatched?.toIso8601String(),
          'lastPlayed': item.lastPlayed?.toIso8601String(),
          'addedDate': item.addedDate?.toIso8601String(),
          'lastModified': item.lastModified?.toIso8601String(),
          'sourceDrive': item.sourceDrive,
        };
      }).toList();

      await file.writeAsString(jsonEncode(list));
    } catch (_) {
      // Ignore write errors
    }
  }
}
