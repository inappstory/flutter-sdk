import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../generated/banner_place_generated.g.dart'
    show BannerViewHostApi, BannerPlaceCallbackFlutterApi, BannerData;
import '../../helpers/id_gen.dart';
import '../../../inappstory_plugin_platform_interface.dart';
import '../banner/android_banner_view.dart';
import '../banner/ios_banner_view.dart';
import '../builders/builders.dart'
    show BannerPlaceLoaderBuilder, BannerPlaceErrorBuilder;
import '../decorators/decorators.dart';

enum BannerPlaceState {
  none,
  loading,
  loaded,
  failed,
}

abstract class BannerPlaceBase extends StatefulWidget {
  const BannerPlaceBase({
    super.key,
    required this.placeId,
    required this.height,
    this.placeDecoration,
    this.listDecoration,
    this.autoLoad = true,
    this.isInteractionEnabled,
    this.bannerPlaceLoaderBuilder,
    this.bannerPlaceErrorBuilder,
    this.onBannerHide,
    this.onActionWith,
    this.onBannerScroll,
    this.onBannerPlaceLoaded,
    this.onBannerPlaceLoadError,
    this.onBannerPlacePreloaded,
    this.onPreloadedError,
    this.hideOnEmpty = true,
    this.loadingTimeout = const Duration(seconds: 10),
  });

  final String placeId;

  final double height;

  final BannerPlaceDecoration? placeDecoration;

  /// Optional padding, spacing and corner radius for a vertical banner list.
  final BannerListDecoration? listDecoration;

  final BannerPlaceLoaderBuilder? bannerPlaceLoaderBuilder;
  final BannerPlaceErrorBuilder? bannerPlaceErrorBuilder;

  final bool autoLoad;
  final bool? isInteractionEnabled;
  final bool hideOnEmpty;
  final Duration loadingTimeout;

  final Function(BannerData? bannerData)? onBannerHide;
  final Function(BannerData bannerData, String widgetEventName,
      Map<String, Object?>? widgetData)? onActionWith;
  final Function(int index)? onBannerScroll;
  final Function(int size, int widgetHeight)? onBannerPlaceLoaded;
  final Function(String message)? onBannerPlaceLoadError;
  final Function()? onBannerPlacePreloaded;
  final Function()? onPreloadedError;

  @protected
  bool get isGrid;

  @protected
  bool get isList => false;

  @protected
  BannerGridDecoration? get gridDecoration => null;

  @override
  State<BannerPlaceBase> createState() => _BannerPlaceState();
}

class _BannerPlaceState extends State<BannerPlaceBase>
    implements BannerPlaceCallbackFlutterApi {
  var _bannerPlaceState = BannerPlaceState.none;

  final bannerWidgetId = idGenerator();

  bool isVisible = false;
  ModalRoute<dynamic>? _currentRoute;
  bool _lastInteractionState = true;
  bool _platformViewCreated = false;
  bool _sdkInitialized = false;
  Timer? _timeoutTimer;
  int? _loadedSize;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _bannerPlaceState = BannerPlaceState.loading;
    BannerPlaceCallbackFlutterApi.setUp(this,
        messageChannelSuffix: bannerWidgetId);
    _checkSdkInitialization();
  }

  Future<void> _checkSdkInitialization() async {
    try {
      final initialized =
          await InappstoryPluginPlatform.instance.isInitialized();
      if (!initialized) {
        _showInitializationError('InAppStory SDK is not initialized');
        return;
      }
      if (mounted) {
        setState(() {
          _sdkInitialized = true;
          _bannerPlaceState = BannerPlaceState.loading;
          _errorMessage = null;
        });
        _startTimeout();
      }
    } catch (error) {
      _showInitializationError(
          'Failed to check InAppStory SDK initialization: $error');
    }
  }

  void _showInitializationError(String message) {
    debugPrint(message);
    onBannerPlaceLoadError(message);
  }

  void _startTimeout() {
    _timeoutTimer?.cancel();
    if (widget.loadingTimeout > Duration.zero) {
      _timeoutTimer = Timer(widget.loadingTimeout, () {
        if (mounted &&
            (_bannerPlaceState == BannerPlaceState.loading ||
                _bannerPlaceState == BannerPlaceState.none)) {
          setState(() {
            _bannerPlaceState = BannerPlaceState.failed;
            _errorMessage = 'Banner loading timed out';
          });
          widget.onBannerPlaceLoadError?.call('Banner loading timed out');
        }
      });
    }
  }

  void _onRouteAnimationChanged() {
    _syncInteractionState();
  }

  void _onRouteStatusChanged(AnimationStatus status) {
    _syncInteractionState();
  }

  void _syncInteractionState() {
    final route = _currentRoute;
    final isRouteCurrent = route?.isCurrent ?? true;
    final isSecondaryZero = (route?.secondaryAnimation?.value ?? 0.0) == 0.0;
    final isRouteActiveAndCurrent = isRouteCurrent && isSecondaryZero;

    final effectiveInteraction =
        (widget.isInteractionEnabled ?? true) && isRouteActiveAndCurrent;

    if (effectiveInteraction != _lastInteractionState) {
      _lastInteractionState = effectiveInteraction;
      if (_platformViewCreated) {
        BannerViewHostApi(messageChannelSuffix: bannerWidgetId)
            .setInteraction(effectiveInteraction)
            .ignore();
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (_currentRoute != route) {
      _currentRoute?.secondaryAnimation
          ?.removeListener(_onRouteAnimationChanged);
      _currentRoute?.secondaryAnimation
          ?.removeStatusListener(_onRouteStatusChanged);
      _currentRoute = route;
      _currentRoute?.secondaryAnimation?.addListener(_onRouteAnimationChanged);
      _currentRoute?.secondaryAnimation
          ?.addStatusListener(_onRouteStatusChanged);
    }
    _syncInteractionState();
  }

  @override
  void didUpdateWidget(covariant BannerPlaceBase oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sdkInitialized) {
      _checkSdkInitialization();
    }
    if (oldWidget.placeId != widget.placeId) {
      _loadedSize = null;
      _errorMessage = null;
      setState(() {
        _bannerPlaceState = BannerPlaceState.loading;
      });
      _startTimeout();
      BannerViewHostApi(messageChannelSuffix: bannerWidgetId)
          .changeBannerPlaceId(widget.placeId)
          .ignore();
    }
    if (oldWidget.isInteractionEnabled != widget.isInteractionEnabled) {
      _syncInteractionState();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool showError = _bannerPlaceState == BannerPlaceState.failed &&
        widget.bannerPlaceErrorBuilder != null;
    final bool isHidden = !showError &&
        widget.hideOnEmpty &&
        (_bannerPlaceState == BannerPlaceState.failed ||
            (_bannerPlaceState == BannerPlaceState.loaded && _loadedSize == 0));

    Widget? placeholder = widget.bannerPlaceLoaderBuilder != null
        ? widget.bannerPlaceLoaderBuilder!(context)
        : const SizedBox.shrink();

    final bool showLoader = _bannerPlaceState == BannerPlaceState.loading ||
        _bannerPlaceState == BannerPlaceState.none;

    return Offstage(
      offstage: isHidden,
      child: SizedBox(
        height: widget.height,
        width: MediaQuery.of(context).size.width,
        child: VisibilityDetector(
          key: ValueKey(bannerWidgetId),
          onVisibilityChanged: (VisibilityInfo info) {
            if (info.visibleFraction > 0.0) {
              isVisible = true;
            } else {
              isVisible = false;
            }
          },
          child: Stack(
            children: [
              if (_sdkInitialized) buildPlatformView(context),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !showLoader,
                  child: AnimatedOpacity(
                    opacity: showLoader ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: placeholder,
                  ),
                ),
              ),
              if (showError)
                Positioned.fill(
                  child: widget.bannerPlaceErrorBuilder!(
                      context, _errorMessage ?? 'Failed to load banner'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget buildPlatformView(BuildContext context) {
    if (Platform.isAndroid) {
      return SizedBox(
        height: widget.height,
        width: MediaQuery.of(context).size.width,
        child: AndroidBannerView(
          bannerWidgetId: bannerWidgetId,
          placeId: widget.placeId,
          decoration: widget.placeDecoration,
          autoLoad: widget.autoLoad,
          layoutType: widget.isGrid
              ? 'grid'
              : widget.isList
                  ? 'list'
                  : 'carousel',
          gridDecoration: widget.gridDecoration,
          listDecoration: widget.listDecoration,
          onPlatformViewCreated: () {
            _platformViewCreated = true;
            if (!_lastInteractionState) {
              BannerViewHostApi(messageChannelSuffix: bannerWidgetId)
                  .setInteraction(false)
                  .ignore();
            }
          },
        ),
      );
    }
    if (Platform.isIOS) {
      return SizedBox(
        height: widget.height,
        width: MediaQuery.of(context).size.width,
        child: IosBannerView(
          bannerWidgetId: bannerWidgetId,
          placeId: widget.placeId,
          decoration: widget.placeDecoration,
          autoLoad: widget.autoLoad,
          layoutType: widget.isGrid
              ? 'grid'
              : widget.isList
                  ? 'list'
                  : 'carousel',
          gridDecoration: widget.gridDecoration,
          listDecoration: widget.listDecoration,
          onPlatformViewCreated: () {
            _platformViewCreated = true;
            if (!_lastInteractionState) {
              BannerViewHostApi(messageChannelSuffix: bannerWidgetId)
                  .setInteraction(false)
                  .ignore();
            }
          },
        ),
      );
    }
    return const Center(
      child: Text('Unknown platform'),
    );
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _currentRoute?.secondaryAnimation?.removeListener(_onRouteAnimationChanged);
    _currentRoute?.secondaryAnimation
        ?.removeStatusListener(_onRouteStatusChanged);
    _currentRoute = null;
    BannerViewHostApi(messageChannelSuffix: bannerWidgetId)
        .deInitBannerPlace()
        .ignore();
    BannerPlaceCallbackFlutterApi.setUp(null,
        messageChannelSuffix: bannerWidgetId);
    super.dispose();
  }

  @override
  Future<void> onActionWith(BannerData bannerData, String widgetEventName,
      Map<String, Object?>? widgetData) async {
    if (isVisible) {
      widget.onActionWith?.call(bannerData, widgetEventName, widgetData);
    }
  }

  @override
  Future<void> onBannerHide(BannerData? bannerData) async {
    if (isVisible) {
      widget.onBannerHide?.call(bannerData);
    }
  }

  @override
  Future<void> onBannerPlaceLoaded(int size, int widgetHeight) async {
    _timeoutTimer?.cancel();
    _loadedSize = size;
    widget.onBannerPlaceLoaded?.call(size, widgetHeight);
    if (mounted) {
      setState(() {
        _bannerPlaceState = BannerPlaceState.loaded;
      });
    }
  }

  @override
  Future<void> onBannerPlaceLoadError(String message) async {
    _timeoutTimer?.cancel();
    _errorMessage = message;
    widget.onBannerPlaceLoadError?.call(message);
    if (mounted) {
      setState(() {
        _bannerPlaceState = BannerPlaceState.failed;
      });
    }
  }

  @override
  Future<void> onBannerPlacePreloaded() async {
    widget.onBannerPlacePreloaded?.call();
  }

  @override
  Future<void> onBannerPlacePreloadedError() async {
    widget.onPreloadedError?.call();
  }

  @override
  Future<void> onBannerScroll(int index) async {
    if (isVisible) {
      widget.onBannerScroll?.call(index);
    }
  }
}

@Deprecated(
  'Ignored since 0.11.0. Use PlaceholderDecoration with '
  'AppearanceManager.instance.setBannersPlaceholder instead.',
)
class BannerDecoration {
  Color? color;
  String? image;

  BannerDecoration({
    this.color,
    this.image,
  });
}
