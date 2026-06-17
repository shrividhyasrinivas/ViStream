import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_desktop/services/network_video_resolver.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    // Disable the default flutter_test mock HTTP client to allow real network requests
    HttpOverrides.global = null;
  });

  // Mock path_provider channel
  setUp(() {
    const MethodChannel channel = MethodChannel('plugins.flutter.io/path_provider');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
      if (methodCall.method == 'getApplicationSupportDirectory') {
        return '.'; // Redirect application support directory to the local folder for testing
      }
      return null;
    });
  });

  test('NetworkVideoResolver basic checks', () async {
    final isAvailable = await NetworkVideoResolver.isNetworkAvailable();
    print('Network available check: $isAvailable');
    
    final path = await NetworkVideoResolver.getYtDlpPath();
    print('yt-dlp storage path: $path');
    
    final isInstalled = await NetworkVideoResolver.isYtDlpInstalled();
    print('yt-dlp is installed locally: $isInstalled');
    
    if (isAvailable) {
      if (!isInstalled) {
        print('Downloading yt-dlp tool during test...');
        await NetworkVideoResolver.downloadYtDlp(
          onProgress: (p) {
            print('Progress: ${(p * 100).toStringAsFixed(1)}%');
          },
        );
      }
      
      expect(await NetworkVideoResolver.isYtDlpInstalled(), isTrue);
      
      print('Resolving test YouTube URL...');
      const youtubeUrl = 'https://www.youtube.com/watch?v=aqz-KE-bpKQ';
      final resolved = await NetworkVideoResolver.resolveUrl(youtubeUrl);
      print('Resolved stream URL: $resolved');
      expect(resolved, isNotEmpty);
      expect(resolved.startsWith('http'), isTrue);
    }
  });
}
