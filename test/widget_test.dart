import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';

import 'package:video_player_desktop/main.dart';

void main() {
  testWidgets('App renders smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(const VideoPlayerApp());
    // Basic smoke test — app renders without crashing.
    expect(find.text('Video Player'), findsWidgets);
  });
}
