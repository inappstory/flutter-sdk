import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'android_video_story_player.dart';
import 'story_placeholder.dart';

/// Plays a story's video cover, or shows its background color while the
/// video is loading.
///
/// The video plays muted and in a loop, and pauses when it is not visible.
class VideoStoryPlaceholder extends StatelessWidget {
  /// Creates a placeholder that plays [videoFile].
  ///
  /// [storyBackgroundColor] is shown while the video is loading.
  const VideoStoryPlaceholder({
    super.key,
    required this.videoFile,
    required this.storyBackgroundColor,
    this.coverFile,
  });

  /// The video file played muted and in a loop.
  final File videoFile;

  /// The background color shown until the video is ready.
  final Color storyBackgroundColor;

  /// The image displayed over the video until its first frame is available.
  final File? coverFile;

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final image = coverFile;
      final cover = image == null
          ? StoryPlaceholder(backgroundColor: storyBackgroundColor)
          : ColoredBox(
              color: storyBackgroundColor,
              child: Image.file(
                image,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  FlutterError.reportError(
                    FlutterErrorDetails(
                      exception: error,
                      stack: stackTrace,
                      context: ErrorDescription('loading a story video cover'),
                    ),
                  );
                  return const SizedBox.expand();
                },
              ),
            );
      return AndroidVideoStoryPlayer(
        key: ValueKey(videoFile.path),
        path: videoFile.path,
        backgroundColor: storyBackgroundColor,
        cover: cover,
      );
    }

    return _FlutterVideoStoryPlayer(
      videoFile: videoFile,
      storyBackgroundColor: storyBackgroundColor,
    );
  }
}

class _FlutterVideoStoryPlayer extends StatefulWidget {
  const _FlutterVideoStoryPlayer({
    required this.videoFile,
    required this.storyBackgroundColor,
  });

  final File videoFile;
  final Color storyBackgroundColor;

  @override
  State<_FlutterVideoStoryPlayer> createState() =>
      _FlutterVideoStoryPlayerState();
}

class _FlutterVideoStoryPlayerState extends State<_FlutterVideoStoryPlayer> {
  late VideoPlayerController controller;

  @override
  void initState() {
    super.initState();
    controller = VideoPlayerController.file(
      widget.videoFile,
      videoPlayerOptions: VideoPlayerOptions(
        allowBackgroundPlayback: false,
        mixWithOthers: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videoFile = widget.videoFile;

    if (controller.value.isInitialized) {
      return VisibilityDetector(
        key: ObjectKey(videoFile),
        onVisibilityChanged: (VisibilityInfo info) {
          if (info.visibleFraction == 0) {
            if (mounted) {
              controller.pause();
            }
          } else {
            controller.play();
          }
        },
        child: VideoPlayer(controller),
      );
    }
    return FutureBuilder(
      future: _prepareVideoController(videoFile),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          return VisibilityDetector(
            key: ObjectKey(videoFile),
            onVisibilityChanged: (VisibilityInfo info) async {
              if (info.visibleFraction == 0) {
                if (mounted) {
                  await controller.pause();
                }
              } else {
                await controller.play();
              }
            },
            child: VideoPlayer(controller),
          );
        } else {
          return StoryPlaceholder(backgroundColor: widget.storyBackgroundColor);
        }
      },
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _prepareVideoController(File videoFile) async {
    if (controller.value.isInitialized) {
      return;
    }
    await controller.initialize();
    await controller.setVolume(0.0);
    await controller.setLooping(true);
    if (mounted) setState(() {});
  }
}
