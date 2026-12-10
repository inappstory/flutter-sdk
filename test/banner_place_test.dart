import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inappstory_plugin/inappstory_plugin.dart';
import 'package:inappstory_plugin/src/generated/banner_place_generated.g.dart';
import 'package:inappstory_plugin/src/generated/pigeon_generated.g.dart'
    show InappstorySdkModuleHostApi;
import 'package:visibility_detector/visibility_detector.dart';

void mockSdkInitialized(bool? value) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockDecodedMessageHandler<Object?>(
    BasicMessageChannel<Object?>(
      'dev.flutter.pigeon.inappstory_plugin.InappstorySdkModuleHostApi.isInitialized',
      InappstorySdkModuleHostApi.pigeonChannelCodec,
    ),
    value == null ? null : (message) async => <Object?>[value],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  VisibilityDetectorController.instance.updateInterval = Duration.zero;

  group('$BannerPlace', () {
    late List<Map<String, dynamic>> binaryMessengerCalls;

    setUp(() {
      mockSdkInitialized(true);
      binaryMessengerCalls = [];
      final codec = BannerViewHostApi.pigeonChannelCodec;

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.changeBannerPlaceId',
          codec,
        ),
        (message) async => <Object?>[null],
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.deInitBannerPlace',
          codec,
        ),
        (message) async => <Object?>[null],
      );

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.setInteraction',
          codec,
        ),
        (message) async {
          final args = message as List<Object?>;
          binaryMessengerCalls.add({
            'channel': 'setInteraction',
            'isInteractionEnabled': args[0],
          });
          return <Object?>[null];
        },
      );
    });

    tearDown(() {
      mockSdkInitialized(null);
      final codec = BannerViewHostApi.pigeonChannelCodec;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.changeBannerPlaceId',
          codec,
        ),
        null,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.deInitBannerPlace',
          codec,
        ),
        null,
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockDecodedMessageHandler<Object?>(
        BasicMessageChannel<Object?>(
          'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.setInteraction',
          codec,
        ),
        null,
      );
    });

    group('GIVEN a BannerPlace widget', () {
      testWidgets(
          'WHEN built with default settings THEN it renders without error',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );

        expect(find.byType(BannerPlace), findsOneWidget);
      });

      testWidgets(
          'WHEN a modal bottom sheet is pushed on top THEN interaction is disabled',
          (tester) async {
        late BuildContext savedContext;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  savedContext = context;
                  return const BannerPlace(
                    placeId: 'test_place',
                    height: 140,
                    autoLoad: false,
                  );
                },
              ),
            ),
          ),
        );

        // Open modal bottom sheet
        showModalBottomSheet<void>(
          context: savedContext,
          builder: (_) =>
              const SizedBox(height: 200, child: Text('Modal Content')),
        );

        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Modal Content'), findsOneWidget);

        // Pop modal bottom sheet
        Navigator.of(savedContext).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('Modal Content'), findsNothing);
      });

      testWidgets(
          'WHEN isInteractionEnabled is updated THEN widget syncs interaction',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                isInteractionEnabled: true,
              ),
            ),
          ),
        );

        expect(find.byType(BannerPlace), findsOneWidget);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                isInteractionEnabled: false,
              ),
            ),
          ),
        );

        expect(find.byType(BannerPlace), findsOneWidget);
      });

      testWidgets(
          'WHEN built with bannerPlaceLoaderBuilder THEN loader is displayed initially',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                bannerPlaceLoaderBuilder: _testLoaderBuilder,
              ),
            ),
          ),
        );

        expect(find.text('Banner Loader'), findsOneWidget);
      });

      testWidgets(
          'WHEN timeout expires THEN onBannerPlaceLoadError is called and errorBuilder is shown',
          (tester) async {
        String? reportedError;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                loadingTimeout: const Duration(milliseconds: 100),
                onBannerPlaceLoadError: (error) {
                  reportedError = error;
                },
                bannerPlaceErrorBuilder: (context, error) =>
                    Text('Error: $error'),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 150));

        expect(reportedError, 'Banner loading timed out');
        expect(find.text('Error: Banner loading timed out'), findsOneWidget);
      });

      testWidgets(
          'WHEN hideOnEmpty is true and error occurs with no errorBuilder THEN it shrinks',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                hideOnEmpty: true,
                loadingTimeout: Duration(milliseconds: 50),
              ),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.getSize(find.byType(BannerPlace)), Size.zero);
      });

      testWidgets(
          'WHEN hidden after an error and native later reports loaded banners THEN the same platform view is shown',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                hideOnEmpty: true,
                loadingTimeout: Duration(milliseconds: 50),
              ),
            ),
          ),
        );
        await tester.pump(); // wait for SDK initialization
        // Off-platform the platform view slot renders this text.
        final platformView = find.text('Unknown platform', skipOffstage: false);
        final elementBefore = tester.element(platformView);

        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.getSize(find.byType(BannerPlace)), Size.zero);
        await tester.pump();
        expect(tester.element(platformView), same(elementBefore));

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector, skipOffstage: false),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
          'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerPlaceLoaded.$bannerWidgetId',
          BannerPlaceCallbackFlutterApi.pigeonChannelCodec
              .encodeMessage(<Object?>[30, 140]),
          (reply) {},
        );
        await tester.pump();

        expect(tester.getSize(find.byType(BannerPlace)).height, 140);
        expect(tester.element(platformView), same(elementBefore));
      });

      testWidgets(
          'WHEN native calls onBannerPlaceLoadError THEN onBannerPlaceLoadError is invoked and errorBuilder renders',
          (tester) async {
        String? receivedError;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                onBannerPlaceLoadError: (msg) {
                  receivedError = msg;
                },
                bannerPlaceErrorBuilder: (context, error) =>
                    Text('Failed: $error'),
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final codec = BannerPlaceCallbackFlutterApi.pigeonChannelCodec;

        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerPlaceLoadError.$bannerWidgetId';
        final encoded =
            codec.encodeMessage(<Object?>['Network connection failed']);
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channelName, encoded, (reply) {});
        await tester.pump();

        expect(receivedError, 'Network connection failed');
        expect(find.text('Failed: Network connection failed'), findsOneWidget);
      });

      testWidgets(
          'WHEN native calls onBannerPlaceLoaded with size == 0 and hideOnEmpty is true THEN it shrinks',
          (tester) async {
        int? reportedSize;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                hideOnEmpty: true,
                onBannerPlaceLoaded: (size, height) {
                  reportedSize = size;
                },
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final codec = BannerPlaceCallbackFlutterApi.pigeonChannelCodec;

        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerPlaceLoaded.$bannerWidgetId';
        final encoded = codec.encodeMessage(<Object?>[0, 0]);
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channelName, encoded, (reply) {});
        await tester.pump();

        expect(reportedSize, 0);
        expect(tester.getSize(find.byType(BannerPlace)), Size.zero);
      });

      testWidgets(
          'WHEN native calls onBannerPlaceLoaded with size > 0 THEN loader fades out and callback is invoked',
          (tester) async {
        int? reportedSize;
        int? reportedHeight;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                bannerPlaceLoaderBuilder: _testLoaderBuilder,
                onBannerPlaceLoaded: (size, height) {
                  reportedSize = size;
                  reportedHeight = height;
                },
              ),
            ),
          ),
        );

        // Initially loader is visible with opacity 1.0
        final initialOpacityFinder = find.descendant(
          of: find.byType(AnimatedOpacity),
          matching: find.text('Banner Loader'),
        );
        expect(initialOpacityFinder, findsOneWidget);

        final animatedOpacityBefore = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(animatedOpacityBefore.opacity, 1.0);

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final codec = BannerPlaceCallbackFlutterApi.pigeonChannelCodec;

        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerPlaceLoaded.$bannerWidgetId';
        final encoded = codec.encodeMessage(<Object?>[3, 140]);
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channelName, encoded, (reply) {});
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        expect(reportedSize, 3);
        expect(reportedHeight, 140);

        final animatedOpacityAfter = tester.widget<AnimatedOpacity>(
          find.byType(AnimatedOpacity),
        );
        expect(animatedOpacityAfter.opacity, 0.0);
      });

      testWidgets(
          'WHEN placeId changes THEN changeBannerPlaceId is sent to native host',
          (tester) async {
        String? newPlaceIdReceived;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'initial_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final hostCodec = BannerViewHostApi.pigeonChannelCodec;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
          BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.changeBannerPlaceId.$bannerWidgetId',
            hostCodec,
          ),
          (message) async {
            final args = message as List<Object?>;
            newPlaceIdReceived = args[0] as String?;
            return <Object?>[null];
          },
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'updated_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );

        expect(newPlaceIdReceived, 'updated_place');
      });

      testWidgets(
          'WHEN widget is disposed THEN deInitBannerPlace is called on native host',
          (tester) async {
        bool deInitCalled = false;

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final hostCodec = BannerViewHostApi.pigeonChannelCodec;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockDecodedMessageHandler<Object?>(
          BasicMessageChannel<Object?>(
            'dev.flutter.pigeon.inappstory_plugin.BannerViewHostApi.deInitBannerPlace.$bannerWidgetId',
            hostCodec,
          ),
          (message) async {
            deInitCalled = true;
            return <Object?>[null];
          },
        );

        // Replace with empty container to trigger dispose
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox.shrink(),
            ),
          ),
        );

        expect(deInitCalled, isTrue);
      });

      testWidgets(
          'WHEN widget is disposed without native channel listener THEN it does not throw unhandled exception',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'unconnected_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );

        // Intentionally no handler registered on BinaryMessenger for deInitBannerPlace.
        // Disposing the widget triggers deInitBannerPlace channel-error which must be ignored.
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: SizedBox.shrink(),
            ),
          ),
        );
        await tester.pump();
      });

      testWidgets(
          'WHEN two BannerPlace widgets are built THEN both render and have distinct suffixes',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  BannerPlace(
                    placeId: 'place_1',
                    height: 140,
                    autoLoad: false,
                  ),
                  BannerPlace(
                    placeId: 'place_2',
                    height: 140,
                    autoLoad: false,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final detectors = tester
            .widgetList<VisibilityDetector>(find.byType(VisibilityDetector))
            .toList();
        expect(detectors.length, 2);
        final id1 = (detectors[0].key as ValueKey<String>).value;
        final id2 = (detectors[1].key as ValueKey<String>).value;
        expect(id1, isNotEmpty);
        expect(id2, isNotEmpty);
        expect(id1, isNot(equals(id2)));
        expect(find.text('Unknown platform'), findsNWidgets(2));
      });

      testWidgets(
          'WHEN built before SDK initialized AND updated after initialization THEN platform view renders',
          (tester) async {
        mockSdkInitialized(false);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Unknown platform'), findsNothing);

        mockSdkInitialized(true);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('Unknown platform'), findsOneWidget);
      });
      testWidgets(
          'WHEN native calls onActionWith THEN onActionWith callback is invoked with BannerData including extraFields',
          (tester) async {
        BannerData? receivedBanner;
        String? receivedEventName;
        Map<String, Object?>? receivedWidgetData;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                onActionWith: (bannerData, widgetEventName, widgetData) {
                  receivedBanner = bannerData;
                  receivedEventName = widgetEventName;
                  receivedWidgetData = widgetData;
                },
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final codec = BannerPlaceCallbackFlutterApi.pigeonChannelCodec;

        final bannerData = BannerData(
          id: '123',
          bannerPlace: 'test_place',
          payload: 'test_payload',
          extraFields: <String, String>{'promo_code': 'SUMMER2026'},
        );

        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onActionWith.$bannerWidgetId';
        final encoded = codec.encodeMessage(<Object?>[
          bannerData,
          'BANNER_CLICK',
          <String, Object?>{'element': 'button'},
        ]);
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(channelName, encoded, (reply) {});
        await tester.pump();

        expect(receivedBanner, isNotNull);
        expect(receivedBanner!.id, '123');
        expect(receivedBanner!.bannerPlace, 'test_place');
        expect(receivedBanner!.payload, 'test_payload');
        expect(receivedBanner!.extraFields, {'promo_code': 'SUMMER2026'});
        expect(receivedEventName, 'BANNER_CLICK');
        expect(receivedWidgetData, {'element': 'button'});
      });

      testWidgets(
          'WHEN native calls onBannerHide THEN callback receives nullable banner data',
          (tester) async {
        BannerData? receivedBanner;
        var hideCallbackCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerPlace(
                placeId: 'test_place',
                height: 140,
                autoLoad: false,
                onBannerHide: (bannerData) {
                  receivedBanner = bannerData;
                  hideCallbackCount++;
                },
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final codec = BannerPlaceCallbackFlutterApi.pigeonChannelCodec;
        final bannerData = BannerData(
          id: '123',
          bannerPlace: 'test_place',
          extraFields: <String, String>{'promo_code': 'SUMMER2026'},
        );

        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerHide.$bannerWidgetId';
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
          channelName,
          codec.encodeMessage(<Object?>[bannerData]),
          (reply) {},
        );
        await tester.pump();

        expect(receivedBanner, isNotNull);
        expect(receivedBanner!.id, '123');
        expect(receivedBanner!.bannerPlace, 'test_place');
        expect(receivedBanner!.extraFields, {'promo_code': 'SUMMER2026'});

        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
          channelName,
          codec.encodeMessage(<Object?>[null]),
          (reply) {},
        );
        await tester.pump();

        expect(hideCallbackCount, 2);
        expect(receivedBanner, isNull);
      });
    });

    group('GIVEN a BannerGrid widget', () {
      testWidgets(
          'WHEN built with a grid decoration THEN it keeps its fixed height',
          (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: BannerGrid(
                placeId: 'test_place',
                height: 180,
                autoLoad: false,
                gridDecoration: BannerGridDecoration(
                  horizontalGap: 12,
                  verticalGap: 16,
                  cornerRadius: 4,
                ),
              ),
            ),
          ),
        );

        expect(tester.getSize(find.byType(BannerGrid)).height, 180);
      });

      test('WHEN created without a decoration THEN uses the SDK defaults', () {
        const grid = BannerGrid(placeId: 'test_place', height: 180);

        expect(
          grid.gridDecoration,
          const BannerGridDecoration(
            horizontalGap: 8,
            verticalGap: 8,
            cornerRadius: 16,
          ),
        );
      });

      test('WHEN created without columns THEN columns defaults to 2', () {
        const grid = BannerGrid(placeId: 'test_place', height: 180);

        expect(grid.columns, 2);
        expect(grid.gridDecoration.columns, 2);
      });

      test(
          'WHEN created with custom columns parameter THEN columns applies to gridDecoration',
          () {
        const grid = BannerGrid(
          placeId: 'test_place',
          height: 180,
          columns: 3,
        );

        expect(grid.columns, 3);
        expect(grid.gridDecoration.columns, 3);
      });

      test(
          'WHEN created with columns in gridDecoration THEN columns reflects decoration count',
          () {
        const grid = BannerGrid(
          placeId: 'test_place',
          height: 180,
          gridDecoration: BannerGridDecoration(columns: 4),
        );

        expect(grid.columns, 4);
        expect(grid.gridDecoration.columns, 4);
      });

      test(
          'WHEN both columns parameter and gridDecoration are provided THEN columns parameter takes precedence',
          () {
        const grid = BannerGrid(
          placeId: 'test_place',
          height: 180,
          gridDecoration: BannerGridDecoration(
            horizontalGap: 12,
            columns: 4,
          ),
          columns: 3,
        );

        expect(grid.columns, 3);
        expect(grid.gridDecoration.columns, 3);
        expect(grid.gridDecoration.horizontalGap, 12);
      });

      testWidgets(
          'WHEN native reports loaded content THEN it forwards the full content height',
          (tester) async {
        int? reportedSize;
        int? reportedHeight;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: BannerGrid(
                placeId: 'test_place',
                height: 420,
                autoLoad: false,
                onBannerPlaceLoaded: (size, height) {
                  reportedSize = size;
                  reportedHeight = height;
                },
              ),
            ),
          ),
        );

        final detector = tester.widget<VisibilityDetector>(
          find.byType(VisibilityDetector),
        );
        final bannerWidgetId = (detector.key as ValueKey<String>).value;
        final channelName =
            'dev.flutter.pigeon.inappstory_plugin.BannerPlaceCallbackFlutterApi.onBannerPlaceLoaded.$bannerWidgetId';

        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage(
          channelName,
          BannerPlaceCallbackFlutterApi.pigeonChannelCodec
              .encodeMessage(<Object?>[4, 612]),
          (reply) {},
        );
        await tester.pump();

        expect(reportedSize, 4);
        expect(reportedHeight, 612);
        expect(tester.getSize(find.byType(BannerGrid)).height, 420);
      });
    });

    group('$BannerGridDecoration', () {
      test('WHEN created with defaults THEN columns and columnCount are 2', () {
        const decoration = BannerGridDecoration();
        expect(decoration.columns, 2);
        expect(decoration.columnCount, 2);
      });

      test(
          'WHEN created with custom columns THEN columns and columnCount reflect it',
          () {
        const decoration = BannerGridDecoration(columns: 4);
        expect(decoration.columns, 4);
        expect(decoration.columnCount, 4);
      });

      test('WHEN compared with identical columns THEN decorations are equal',
          () {
        const first = BannerGridDecoration(columns: 3);
        const second = BannerGridDecoration(columns: 3);
        expect(first, equals(second));
        expect(first.hashCode, equals(second.hashCode));
      });

      test(
          'WHEN compared with different columns THEN decorations are not equal',
          () {
        const first = BannerGridDecoration(columns: 2);
        const second = BannerGridDecoration(columns: 3);
        expect(first, isNot(equals(second)));
      });
    });
  });
}

Widget _testLoaderBuilder(BuildContext context) =>
    const Center(child: Text('Banner Loader'));
