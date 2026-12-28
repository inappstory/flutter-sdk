import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inappstory_plugin/src/widgets/placeholders/story_placeholder.dart';
import 'package:inappstory_plugin/src/widgets/placeholders/video_story_placeholder.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  group('$VideoStoryPlaceholder', () {
    group('GIVEN an Android target platform', () {
      testWidgets(
          'WHEN the native player has no frame THEN the cover stays visible',
          (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.android;
        try {
          final platformViewsChannel = SystemChannels.platform_views;
          final viewChannel = MethodChannel('ias-video-view/0');
          final visibilityCalls = <String>[];
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(
            platformViewsChannel,
            (call) async => null,
          );
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(viewChannel, (call) async {
            visibilityCalls.add(call.method);
            return null;
          });
          addTearDown(() {
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(platformViewsChannel, null);
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
                .setMockMethodCallHandler(viewChannel, null);
          });

          await tester.pumpWidget(
            Directionality(
              textDirection: TextDirection.ltr,
              child: SizedBox(
                width: 200,
                height: 200,
                child: VideoStoryPlaceholder(
                  videoFile: File('/tmp/story-video.mp4'),
                  storyBackgroundColor: const Color(0xff123456),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();

          expect(find.byType(AndroidView), findsOneWidget);
          expect(find.byType(StoryPlaceholder), findsOneWidget);
          expect(visibilityCalls, contains('play'));

          await TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .handlePlatformMessage(
            'ias-video-view/0',
            const StandardMethodCodec().encodeMethodCall(
              const MethodCall('frameAvailable', true),
            ),
            (_) {},
          );
          await tester.pump();
          expect(find.byType(StoryPlaceholder), findsNothing);

          await TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .handlePlatformMessage(
            'ias-video-view/0',
            const StandardMethodCodec().encodeMethodCall(
              const MethodCall('frameAvailable', false),
            ),
            (_) {},
          );
          await tester.pump();
          expect(find.byType(StoryPlaceholder), findsOneWidget);

          final visibilityDetector = tester.widget<VisibilityDetector>(
            find.byType(VisibilityDetector),
          );
          visibilityDetector.onVisibilityChanged!(
            VisibilityInfo(
              key: visibilityDetector.key!,
              size: const Size(200, 200),
            ),
          );
          await tester.pump();
          expect(visibilityCalls.last, 'pause');
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    });
  });
}
