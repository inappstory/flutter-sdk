import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:visibility_detector/visibility_detector.dart';

/// Displays a video using the native IAS Android video player.
class AndroidVideoStoryPlayer extends StatefulWidget {
  const AndroidVideoStoryPlayer({
    super.key,
    required this.path,
    required this.backgroundColor,
    required this.cover,
  });

  final String path;
  final Color backgroundColor;
  final Widget cover;

  @override
  State<AndroidVideoStoryPlayer> createState() =>
      _AndroidVideoStoryPlayerState();
}

class _AndroidVideoStoryPlayerState extends State<AndroidVideoStoryPlayer> {
  final _visibilityKey = UniqueKey();
  MethodChannel? _channel;
  bool _isVisible = false;
  bool _frameAvailable = false;

  @override
  Widget build(BuildContext context) {
    return VisibilityDetector(
      key: _visibilityKey,
      onVisibilityChanged: _onVisibilityChanged,
      child: Stack(
        fit: StackFit.expand,
        children: [
          AndroidView(
            viewType: 'ias-video-view',
            layoutDirection: TextDirection.ltr,
            creationParams: <String, Object>{
              'path': widget.path,
              // Keep support for Flutter versions before Color.toARGB32().
              // ignore: deprecated_member_use
              'backgroundColor': widget.backgroundColor.value,
            },
            creationParamsCodec: const StandardMessageCodec(),
            gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
            onPlatformViewCreated: _onPlatformViewCreated,
          ),
          if (!_frameAvailable) IgnorePointer(child: widget.cover),
        ],
      ),
    );
  }

  Future<void> _onVisibilityChanged(VisibilityInfo info) async {
    final isVisible = info.visibleFraction > 0;
    if (!mounted || isVisible == _isVisible) return;

    _isVisible = isVisible;
    await _sendVisibility();
  }

  Future<void> _onPlatformViewCreated(int id) async {
    if (!mounted) return;

    _channel = MethodChannel('ias-video-view/$id')
      ..setMethodCallHandler(_onNativeCall);
    await _sendVisibility();
  }

  Future<void> _onNativeCall(MethodCall call) async {
    if (call.method != 'frameAvailable') {
      throw MissingPluginException('Unknown IAS video event: ${call.method}');
    }

    final available = call.arguments as bool;
    if (mounted && _frameAvailable != available) {
      setState(() => _frameAvailable = available);
    }
  }

  Future<void> _sendVisibility() async {
    final channel = _channel;
    if (channel == null) return;

    await channel.invokeMethod<void>(_isVisible ? 'play' : 'pause');
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    super.dispose();
  }
}
