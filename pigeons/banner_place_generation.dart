import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(PigeonOptions(
  dartOut: 'lib/src/generated/banner_place_generated.g.dart',
  dartOptions: DartOptions(),
  kotlinOut:
      'android/src/main/kotlin/com/inappstory/inappstory_plugin/BannerPlaceGenerated.g.kt',
  kotlinOptions: KotlinOptions(includeErrorClass: false),
  swiftOut:
      'ios/inappstory_plugin/Sources/inappstory_plugin/BannerPlaceGenerated.g.swift',
  swiftOptions: SwiftOptions(includeErrorClass: false),
))
// BannerPlaceManagerHostApi
@HostApi()
abstract class BannerPlaceManagerHostApi {
  void loadBannerPlace(String placeId);

  void reloadBannerPlace(String placeId);

  void preloadBannerPlace(String placeId);

  void showNext(String placeId);

  void showPrevious(String placeId);

  void showByIndex(String placeId, int index);

  void pauseAutoscroll(String placeId);

  void resumeAutoscroll(String placeId);

  void setInteraction(String placeId, bool isInteractionEnabled);
}

class BannerPlaceDecoration {
  late int bannerOffset;
  late int bannersGap;
  late int cornerRadius;
  late bool loop;
}

@FlutterApi()
abstract class BannerPlaceCallbackFlutterApi {
  @asyncCallback
  void onBannerScroll(int index);

  @asyncCallback
  void onBannerPlaceLoaded(int size, int widgetHeight);

  @asyncCallback
  void onBannerHide(BannerData? bannerData);

  @asyncCallback
  void onActionWith(BannerData bannerData, String widgetEventName,
      Map<String, Object?>? widgetData);

  @asyncCallback
  void onBannerPlacePreloaded();

  @asyncCallback
  void onBannerPlacePreloadedError();

  @asyncCallback
  void onBannerPlaceLoadError(String message);
}

@HostApi()
abstract class BannerViewHostApi {
  void changeBannerPlaceId(String newPlaceId);

  void deInitBannerPlace();

  void setInteraction(bool isInteractionEnabled);
}

enum GradientType {
  linear,
  radial,
  sweep,
}

class BannerData {
  late String? id;
  late String? bannerPlace;
  late String? payload;
  late Map<String, String>? extraFields;
}
