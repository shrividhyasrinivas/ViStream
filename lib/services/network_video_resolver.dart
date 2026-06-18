import 'dart:io';
import 'package:path_provider/path_provider.dart';

class NetworkVideoResolver {
  /// Check if the device has internet access by looking up google.com.
  static Future<bool> isNetworkAvailable() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Get the path where the yt-dlp executable should be stored.
  static Future<String> getYtDlpPath() async {
    final supportDir = await getApplicationSupportDirectory();
    final binDir = Directory('${supportDir.path}/bin');
    if (!await binDir.exists()) {
      await binDir.create(recursive: true);
    }
    String exeName = 'yt-dlp';
    if (Platform.isWindows) {
      exeName = 'yt-dlp.exe';
    } else if (Platform.isMacOS) {
      exeName = 'yt-dlp_macos';
    }
    return '${binDir.path}/$exeName';
  }

  /// Check if the yt-dlp executable exists locally.
  static Future<bool> isYtDlpInstalled() async {
    final path = await getYtDlpPath();
    return File(path).existsSync();
  }

  /// Get the download URL for yt-dlp binary based on the OS platform.
  static String getDownloadUrl() {
    if (Platform.isWindows) {
      return 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp.exe';
    } else if (Platform.isMacOS) {
      return 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos';
    } else {
      return 'https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp';
    }
  }

  /// Download the yt-dlp binary with progress reporting.
  static Future<void> downloadYtDlp({void Function(double progress)? onProgress}) async {
    final path = await getYtDlpPath();
    final file = File(path);
    if (file.existsSync()) {
      return; // Already downloaded
    }

    final tempFile = File('$path.tmp');
    if (tempFile.existsSync()) {
      try {
        await tempFile.delete();
      } catch (_) {}
    }

    final downloadUrl = getDownloadUrl();
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);

    try {
      final request = await client.getUrl(Uri.parse(downloadUrl));
      final response = await request.close();

      if (response.statusCode != 200) {
        throw HttpException('Failed to download video tool: HTTP ${response.statusCode}');
      }

      final contentLength = response.contentLength;
      int downloadedBytes = 0;
      final sink = tempFile.openWrite();

      await for (final chunk in response) {
        sink.add(chunk);
        downloadedBytes += chunk.length;
        if (contentLength > 0 && onProgress != null) {
          onProgress(downloadedBytes / contentLength);
        }
      }

      await sink.close();
      await tempFile.rename(path);

      if (!Platform.isWindows) {
        // Mark as executable on macOS/Linux
        await Process.run('chmod', ['+x', path]);
      }
    } catch (e) {
      if (tempFile.existsSync()) {
        try {
          await tempFile.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      client.close();
    }
  }

  /// Resolve the direct streamable video URL using yt-dlp.
  /// If it is a direct raw format link (.mp4, .m3u8, etc.), it can be played directly.
  static Future<String> resolveUrl(String url) async {
    final hasNet = await isNetworkAvailable();
    if (!hasNet) {
      throw const SocketException('No internet connection');
    }

    // Determine if we should attempt yt-dlp extraction
    final isYoutube = url.contains('youtube.com') || url.contains('youtu.be');
    final isInstagram = url.contains('instagram.com');
    final isFacebook = url.contains('facebook.com');
    final isVimeo = url.contains('vimeo.com');
    final isDailymotion = url.contains('dailymotion.com');
    
    // If it's a direct stream/file and doesn't need yt-dlp extraction, return it directly
    final isDirectFile = url.endsWith('.mp4') || 
                         url.endsWith('.m3u8') || 
                         url.endsWith('.mkv') || 
                         url.endsWith('.webm') || 
                         url.endsWith('.avi');

    final needsYtDlp = isYoutube || isInstagram || isFacebook || isVimeo || isDailymotion || !isDirectFile;

    if (!needsYtDlp) {
      return url;
    }

    if (!await isYtDlpInstalled()) {
      throw Exception('Video helper tool (yt-dlp) is not installed.');
    }

    final ytDlpPath = await getYtDlpPath();

    // Query for best combined mp4 stream or best overall single format stream URL.
    final result = await Process.run(ytDlpPath, [
      '-g',
      '-f',
      'best[ext=mp4]/best',
      url
    ]);

    if (result.exitCode != 0) {
      // Fallback without format specification to get any playable stream URL
      final fallbackResult = await Process.run(ytDlpPath, [
        '-g',
        url
      ]);
      if (fallbackResult.exitCode == 0) {
        final lines = (fallbackResult.stdout as String).trim().split('\n');
        if (lines.isNotEmpty && lines[0].isNotEmpty) {
          return lines[0].trim();
        }
      }
      throw Exception('Failed to parse streaming link: ${result.stderr}');
    }

    final lines = (result.stdout as String).trim().split('\n');
    if (lines.isEmpty || lines[0].isEmpty) {
      throw Exception('Video helper tool returned an empty stream URL.');
    }

    return lines[0].trim();
  }
}
