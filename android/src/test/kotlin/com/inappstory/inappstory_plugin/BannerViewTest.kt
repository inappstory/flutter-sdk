package com.inappstory.inappstory_plugin

import PlaceholderDecorationDto
import BannerPlaceCallbackFlutterApi
import BannerData as PigeonBannerData
import com.inappstory.inappstory_plugin.adaptors.BannerPlaceLoadError
import com.inappstory.inappstory_plugin.adaptors.BannerPlaceLoadErrorPayload
import com.inappstory.inappstory_plugin.adaptors.BannerPlacePreloadError
import com.inappstory.inappstory_plugin.adaptors.IASBannerPlaceManagerAdaptor
import com.inappstory.inappstory_plugin.adaptors.LoadBannerPlace
import com.inappstory.inappstory_plugin.adaptors.PauseAutoscroll
import com.inappstory.inappstory_plugin.adaptors.PreloadBannerPlace
import com.inappstory.inappstory_plugin.adaptors.ReloadBannerPlace
import com.inappstory.inappstory_plugin.adaptors.ResumeAutoscroll
import com.inappstory.inappstory_plugin.adaptors.SetInteraction
import com.inappstory.inappstory_plugin.adaptors.SetInteractionPayload
import com.inappstory.inappstory_plugin.adaptors.ShowByIndex
import com.inappstory.inappstory_plugin.adaptors.ShowByIndexPayload
import com.inappstory.inappstory_plugin.adaptors.ShowNext
import com.inappstory.inappstory_plugin.adaptors.ShowPrevious
import com.inappstory.inappstory_plugin.views.BannerPlaceLoadCallbackHandler
import com.inappstory.inappstory_plugin.views.InactiveBannerPlaceLoadCallback
import com.inappstory.inappstory_plugin.views.BannerPlaceholderStore
import com.inappstory.inappstory_plugin.views.CustomBannerCarouselAppearance
import com.inappstory.inappstory_plugin.views.CustomBannerGridAppearance
import com.inappstory.inappstory_plugin.views.BannerCarouselView
import com.inappstory.sdk.banners.BannerCarouselNavigationCallback
import com.inappstory.sdk.banners.BannerData
import com.inappstory.sdk.banners.BannerPlacePreloadCallback
import com.inappstory.sdk.banners.IBannerHideCallback
import com.inappstory.sdk.banners.ui.carousel.BannerCarousel
import android.content.Context
import android.view.View
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.BinaryMessenger
import java.nio.ByteBuffer
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlin.test.assertTrue

class FakeBinaryMessenger : BinaryMessenger {
    val sentMessages = mutableListOf<Pair<String, List<Any?>>>()

    override fun send(channel: String, message: ByteBuffer?) {
        send(channel, message, null)
    }

    override fun send(channel: String, message: ByteBuffer?, callback: BinaryMessenger.BinaryReply?) {
        val args: List<Any?> = if (message != null) {
            message.rewind()
            val decoded = BannerPlaceCallbackFlutterApi.codec.decodeMessage(message)
            if (decoded is List<*>) {
                @Suppress("UNCHECKED_CAST")
                decoded as List<Any?>
            } else {
                emptyList()
            }
        } else {
            emptyList()
        }
        sentMessages.add(Pair(channel, args))

        val replyBuf = BannerPlaceCallbackFlutterApi.codec.encodeMessage(listOf(null))
        replyBuf?.rewind()
        callback?.reply(replyBuf)
    }

    override fun setMessageHandler(channel: String, handler: BinaryMessenger.BinaryMessageHandler?) {}
}

class BannerViewTest {

    @Test
    fun bannerCarousel_whenCreated_registersBannerHideCallback() {
        val context = org.mockito.Mockito.mock(Context::class.java)
        val binding = org.mockito.Mockito.mock(FlutterPlugin.FlutterPluginBinding::class.java)
        org.mockito.Mockito.`when`(binding.binaryMessenger).thenReturn(FakeBinaryMessenger())
        org.mockito.Mockito.`when`(binding.applicationContext).thenReturn(context)

        org.mockito.Mockito.mockConstruction(BannerCarousel::class.java).use { carousels ->
            BannerCarouselView(
                context,
                mapOf(
                    "autoLoad" to false,
                    "placeId" to "test_place",
                    "bannerWidgetId" to "test_widget",
                ),
                binding,
                com.inappstory.sdk.AppearanceManager(),
                IASBannerPlaceManagerAdaptor(binding),
                com.inappstory.inappstory_plugin.views.BannerDataListener(),
                BannerPlaceholderStore { _, _ -> org.mockito.Mockito.mock(View::class.java) },
            )
            val carousel = carousels.constructed().single()
            val hideCallback =
                org.mockito.ArgumentCaptor.forClass(IBannerHideCallback::class.java)

            org.mockito.Mockito.verify(carousel).bannerHideCallback(hideCallback.capture())
            kotlin.test.assertNotNull(hideCallback.value)
        }
    }

    @Test
    fun bannerPlaceLoadCallback_loadError_callsOnBannerPlaceLoadError() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        callback.loadError()

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoadError"))
        assertEquals("Failed to load banner place", args[0])
        assertEquals(false, visibility)
    }

    @Test
    fun bannerPlaceLoadCallback_emptyList_callsOnBannerPlaceLoadedZeroImmediately() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        callback.bannerPlaceLoaded(0, emptyList(), 120)

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(0L, args[0])
        assertEquals(0L, args[1])
        assertEquals(false, visibility)
    }

    @Test
    fun bannerPlaceLoadCallback_nonEmptyList_waitsForBannerLoadedBeforeCallingOnBannerPlaceLoaded() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        val bannerList = listOf(BannerData(1, "test_place", null))
        callback.bannerPlaceLoaded(1, bannerList, 120)

        // Metadata loaded, but content NOT loaded yet: onBannerPlaceLoaded should NOT be sent and visibility should NOT be true
        assertEquals(0, messenger.sentMessages.size)
        assertNull(visibility)

        // Once content finishes rendering (slideJSStatus == 1):
        callback.bannerLoaded(1, true)

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(1L, args[0])
        assertEquals(120L, args[1])
        assertEquals(true, visibility)

        // Subsequent banner loaded should NOT send duplicate onBannerPlaceLoaded
        callback.bannerLoaded(2, false)
        assertEquals(1, messenger.sentMessages.size)
    }

    @Test
    fun bannerPlaceLoadCallback_bannerLoadError_fallsBackToSendingPendingOnBannerPlaceLoaded() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        val bannerList = listOf(BannerData(1, "test_place", null))
        callback.bannerPlaceLoaded(1, bannerList, 150)
        assertEquals(0, messenger.sentMessages.size)
        assertNull(visibility)

        // If banner content fails to load, reveal the carousel with pending size/height so native retry is shown
        callback.bannerLoadError(1, true)
        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(1L, args[0])
        assertEquals(150L, args[1])
        assertEquals(true, visibility)
    }

    @Test
    fun bannerPlaceLoadCallback_contentLoadedBeforeMetadata_callsOnBannerPlaceLoadedAndSetsVisibilityTrue() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        callback.bannerLoaded(1, true)
        assertEquals(0, messenger.sentMessages.size)
        assertNull(visibility)

        val bannerList = listOf(BannerData(1, "test_place", null))
        callback.bannerPlaceLoaded(1, bannerList, 140)

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(1L, args[0])
        assertEquals(140L, args[1])
        assertEquals(true, visibility)
    }

    @Test
    fun bannerPlaceLoadCallback_withoutWaitingForContentLoaded_sendsOnBannerPlaceLoadedImmediately() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it },
            waitForContentLoaded = false
        )

        val bannerList = listOf(BannerData(1, "test_place", null))
        callback.bannerPlaceLoaded(2, bannerList, 160)

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(2L, args[0])
        assertEquals(160L, args[1])
        assertEquals(true, visibility)
    }

    @Test
    fun givenNonEmptyGrid_whenNativeHeightIsMatchParent_thenNoCollapsedHeightIsSent() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            waitForContentLoaded = false,
            waitForLayout = true
        )

        val bannerList = listOf(BannerData(1, "test_place", null))
        callback.bannerPlaceLoaded(1, bannerList, -1)

        assertTrue(messenger.sentMessages.isEmpty(), "Wait for the full grid layout, not height 0")

        callback.onContentLayout(420)
        assertEquals(listOf(1L, 420L), messenger.sentMessages.single().second)
    }

    @Test
    fun bannerPlaceLoadCallback_bannerHidden_updatesSizeAndPreservesHeight() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it },
            waitForContentLoaded = false
        )
        val bannerList = listOf(
            BannerData(1, "test_place", null),
            BannerData(2, "test_place", null)
        )

        callback.bannerPlaceLoaded(2, bannerList, 120)
        messenger.sentMessages.clear()

        callback.bannerHidden()

        assertEquals(listOf(1L, 120L), messenger.sentMessages.single().second)
        assertEquals(true, visibility)

        callback.bannerHidden()

        assertEquals(listOf(0L, 0L), messenger.sentMessages.last().second)
        assertEquals(false, visibility)
    }

    @Test
    fun bannerPlaceLoadCallback_gridHideWaitsForMeasuredHeightAndReportsEmptyAsZero() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it },
            waitForContentLoaded = false,
            waitForLayout = true
        )
        val bannerList = listOf(
            BannerData(1, "test_place", null),
            BannerData(2, "test_place", null)
        )

        callback.bannerPlaceLoaded(2, bannerList, -1)
        callback.onContentLayout(300)
        messenger.sentMessages.clear()

        callback.bannerHidden()

        assertTrue(messenger.sentMessages.isEmpty())
        callback.onContentLayout(200)
        assertEquals(listOf(1L, 200L), messenger.sentMessages.single().second)

        callback.bannerHidden()

        assertEquals(listOf(0L, 0L), messenger.sentMessages.last().second)
        assertEquals(false, visibility)
        callback.onContentLayout(0)
        assertEquals(2, messenger.sentMessages.size)
    }

    @Test
    fun bannerPlaceLoadCallback_bannerListHideReportsNewMeasuredContentHeight() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            waitForContentLoaded = false,
            waitForLayout = true
        )
        val bannerList = listOf(
            BannerData(1, "test_place", null),
            BannerData(2, "test_place", null)
        )

        callback.bannerPlaceLoaded(2, bannerList, -1)
        callback.onContentLayout(360)
        messenger.sentMessages.clear()

        callback.bannerHidden()

        assertTrue(messenger.sentMessages.isEmpty())
        callback.onContentLayout(210)
        assertEquals(listOf(1L, 210L), messenger.sentMessages.single().second)
    }

    @Test
    fun bannerPlaceLoadCallback_resetState_clearsFlags() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() }
        )

        callback.bannerLoaded(1, true)
        assertTrue(callback.hasBannerContentLoaded)

        callback.resetState()
        assertFalse(callback.hasBannerContentLoaded)
        assertFalse(callback.isBannerPlaceLoadedSent)
        assertNull(callback.pendingBannerPlaceLoaded)
    }

    @Test
    fun bannerPlaceLoadCallback_prepareForReload_preservesHasBannerContentLoadedAndClearsSentFlag() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() }
        )

        callback.bannerLoaded(1, true)
        callback.isBannerPlaceLoadedSent = true
        assertTrue(callback.hasBannerContentLoaded)
        assertTrue(callback.isBannerPlaceLoadedSent)

        callback.prepareForReload()
        assertTrue(callback.hasBannerContentLoaded)
        assertFalse(callback.isBannerPlaceLoadedSent)
        assertNull(callback.pendingBannerPlaceLoaded)
    }

    @Test
    fun bannerPlaceLoadCallback_reloadWhenContentLoaded_sendsOnBannerPlaceLoadedImmediately() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        var visibility: Boolean? = null
        val callback = BannerPlaceLoadCallbackHandler(
            placeId = "test_place",
            callbackApi = callbackApi,
            toDp = { it.toLong() },
            onVisibilityChanged = { visibility = it }
        )

        val bannerList = listOf(BannerData(1, "test_place", null))
        // Initial load: metadata + content
        callback.bannerPlaceLoaded(1, bannerList, 120)
        callback.bannerLoaded(1, true)
        assertEquals(1, messenger.sentMessages.size)
        assertEquals(true, visibility)

        // Reload triggered
        callback.prepareForReload()

        // New metadata received on reload
        callback.bannerPlaceLoaded(1, bannerList, 130)

        // Must notify Flutter immediately with new size/height and visibility true without waiting for another bannerLoaded
        assertEquals(2, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[1]
        assertTrue(channel.contains("onBannerPlaceLoaded"))
        assertEquals(1L, args[0])
        assertEquals(130L, args[1])
        assertEquals(true, visibility)
    }

    @Test
    fun bannerCarouselNavigationCallback_onPageSelected_callsOnBannerScroll() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)

        val navCallback = object : BannerCarouselNavigationCallback {
            override fun onPageScrolled(
                position: Int, total: Int, positionOffset: Float, positionOffsetPixels: Int
            ) {}

            override fun onPageSelected(position: Int, total: Int) {
                callbackApi.onBannerScroll(position.toLong()) {}
            }
        }

        navCallback.onPageSelected(3, 10)

        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onBannerScroll"))
        assertEquals(3L, args[0])
    }

    @Test
    fun bannerPlacePreloadCallback_callsOnBannerPlacePreloadedAndError() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)

        val preloadCallback = object : BannerPlacePreloadCallback("test_place") {
            override fun bannerPlaceLoaded(size: Int, bannerData: List<BannerData>) {
                callbackApi.onBannerPlacePreloaded() {}
            }

            override fun loadError() {
                callbackApi.onBannerPlacePreloadedError() {}
            }

            override fun bannerContentLoaded(bannerId: Int, isFirst: Boolean) {}
            override fun bannerContentLoadError(bannerId: Int, isFirst: Boolean) {}
        }

        preloadCallback.bannerPlaceLoaded(2, emptyList())
        assertEquals(1, messenger.sentMessages.size)
        assertTrue(messenger.sentMessages[0].first.contains("onBannerPlacePreloaded"))

        preloadCallback.loadError()
        assertEquals(2, messenger.sentMessages.size)
        assertTrue(messenger.sentMessages[1].first.contains("onBannerPlacePreloadedError"))
    }

    @Test
    fun bannerDataListener_filtersByPlaceId() {
        val messenger = FakeBinaryMessenger()
        val callbackApi = BannerPlaceCallbackFlutterApi(messenger)
        val placeId = "matching_place"

        val bannersDataHandler: (PigeonBannerData, String, Map<String, Any?>?) -> Unit = { bannerData, eventName, widgetData ->
            if (bannerData.bannerPlace == placeId) {
                callbackApi.onActionWith(bannerData, eventName, widgetData) {}
            }
        }

        val matchingBanner = PigeonBannerData(
            id = "1",
            bannerPlace = "matching_place",
            payload = null,
            extraFields = mapOf("key" to "value")
        )
        val mismatchedBanner = PigeonBannerData(id = "2", bannerPlace = "other_place", payload = null)

        // Action with mismatched placeId should not invoke callback
        bannersDataHandler(mismatchedBanner, "CLICK", null)
        assertEquals(0, messenger.sentMessages.size)

        // Action with matching placeId should invoke callback
        bannersDataHandler(matchingBanner, "CLICK", mapOf("foo" to "bar"))
        assertEquals(1, messenger.sentMessages.size)
        val (channel, args) = messenger.sentMessages[0]
        assertTrue(channel.contains("onActionWith"))
        val banner = args[0] as PigeonBannerData
        assertEquals("1", banner.id)
        assertEquals("matching_place", banner.bannerPlace)
        assertEquals(mapOf("key" to "value"), banner.extraFields)
        assertEquals("CLICK", args[1])
    }

    @Test
    fun customBannerCarouselAppearance_customValues() {
        val appearance = CustomBannerCarouselAppearance(
            bannerOffset = 16,
            bannersGap = 8,
            cornerRadius = 12,
            loop = true,
            loadingPlaceholder = { null },
        )

        assertEquals(16, appearance.nextBannerOffset())
        assertEquals(16, appearance.prevBannerOffset())
        assertEquals(8, appearance.bannersGap())
        assertEquals(12, appearance.cornerRadius())
        assertTrue(appearance.loop())
    }

    @Test
    fun givenCarouselWithoutCustomPlaceholder_whenSdkRequestsLoader_thenReturnsNull() {
        val appearance = CustomBannerCarouselAppearance(
            bannerOffset = null,
            bannersGap = null,
            cornerRadius = null,
            loop = null,
            loadingPlaceholder = { null },
        )

        assertNull(appearance.loadingPlaceholder(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun customBannerCarouselAppearance_usesPlaceholderFromProvider() {
        val placeholder = org.mockito.Mockito.mock(View::class.java)
        val appearance = CustomBannerCarouselAppearance(
            bannerOffset = null,
            bannersGap = null,
            cornerRadius = null,
            loop = null,
            loadingPlaceholder = { placeholder },
        )

        assertSame(placeholder, appearance.loadingPlaceholder(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun customBannerGridAppearance_customValues() {
        val appearance = CustomBannerGridAppearance(
            columns = 4,
            horizontalGap = 12,
            verticalGap = 16,
            cornerRadius = 4,
            loadingPlaceholder = { null },
        )

        assertEquals(4, appearance.columnCount())
        assertEquals(12, appearance.horizontalGap())
        assertEquals(16, appearance.verticalGap())
        assertEquals(4, appearance.cornerRadius())
    }

    @Test
    fun customBannerGridAppearance_customColumnCount() {
        val appearance = CustomBannerGridAppearance(
            columns = 3,
            horizontalGap = null,
            verticalGap = null,
            cornerRadius = null,
            loadingPlaceholder = { null },
        )

        assertEquals(3, appearance.columnCount())
    }

    @Test
    fun customBannerGridAppearance_nullColumnCount_fallBackToSdkDefault() {
        val appearance = CustomBannerGridAppearance(
            columns = null,
            horizontalGap = null,
            verticalGap = null,
            cornerRadius = null,
            loadingPlaceholder = { null },
        )

        assertEquals(2, appearance.columnCount())
    }

    @Test
    fun customBannerGridAppearance_nullValues_fallBackToSdkDefaults() {
        val appearance = CustomBannerGridAppearance(
            columns = null,
            horizontalGap = null,
            verticalGap = null,
            cornerRadius = null,
            loadingPlaceholder = { null },
        )

        assertEquals(2, appearance.columnCount())
        assertEquals(8, appearance.horizontalGap())
        assertEquals(8, appearance.verticalGap())
        assertEquals(16, appearance.cornerRadius())
    }

    @Test
    fun givenGridWithoutCustomPlaceholder_whenSdkRequestsLoader_thenReturnsNull() {
        val appearance = CustomBannerGridAppearance(
            horizontalGap = null,
            verticalGap = null,
            cornerRadius = null,
            loadingPlaceholder = { null },
        )

        assertNull(appearance.loadingPlaceholder(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun customBannerGridAppearance_usesPlaceholderFromProvider() {
        val placeholder = org.mockito.Mockito.mock(View::class.java)
        val appearance = CustomBannerGridAppearance(
            horizontalGap = null,
            verticalGap = null,
            cornerRadius = null,
            loadingPlaceholder = { placeholder },
        )

        assertSame(placeholder, appearance.loadingPlaceholder(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun bannerPlaceholderStore_withoutDecoration_returnsNull() {
        val store = BannerPlaceholderStore { _, _ -> error("must not build a view") }

        assertNull(store.createView(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun bannerPlaceholderStore_withEmptyDecoration_returnsNull() {
        val store = BannerPlaceholderStore { _, _ -> error("must not build a view") }
        store.decoration = PlaceholderDecorationDto(color = null, image = null)

        assertNull(store.createView(org.mockito.Mockito.mock(Context::class.java)))
    }

    @Test
    fun bannerPlaceholderStore_readsLatestDecorationOnEachCall() {
        val built = mutableListOf<PlaceholderDecorationDto>()
        val view = org.mockito.Mockito.mock(View::class.java)
        val store = BannerPlaceholderStore { _, decoration -> built.add(decoration); view }
        val context = org.mockito.Mockito.mock(Context::class.java)

        store.decoration = PlaceholderDecorationDto(color = 0xFFFF0000L, image = null)
        assertSame(view, store.createView(context))
        store.decoration = PlaceholderDecorationDto(color = null, image = "assets/loader.png")
        store.createView(context)
        store.decoration = null
        assertNull(store.createView(context))

        assertEquals(
            listOf(
                PlaceholderDecorationDto(color = 0xFFFF0000L, image = null),
                PlaceholderDecorationDto(color = null, image = "assets/loader.png"),
            ),
            built,
        )
    }

    @Test
    fun dummyBannerPlaceLoadCallback_hasNonNullBannerPlaceAndSafeCallbacks() {
        val dummy = InactiveBannerPlaceLoadCallback

        // Must be non-null so BannerCarousel.loadCallback does not throw NullPointerException on callback.bannerPlace()
        assertEquals("", dummy.bannerPlace())
        dummy.bannerPlaceLoaded(0, emptyList(), 0)
        dummy.loadError()
        dummy.bannerLoaded(1, true)
        dummy.bannerLoadError(1, false)
    }

    @Test
    fun bannerPlaceManagerAdaptor_beforeSdkInit_doesNotEmitEvents() {
        val binding = org.mockito.Mockito.mock(FlutterPlugin.FlutterPluginBinding::class.java)
        val messenger = FakeBinaryMessenger()
        org.mockito.Mockito.`when`(binding.binaryMessenger).thenReturn(messenger)

        val adaptor = IASBannerPlaceManagerAdaptor(binding)
        var loadEventReceived = false
        var reloadEventReceived = false
        var preloadEventReceived = false
        var showNextEventReceived = false
        var showPreviousEventReceived = false
        var showByIndexEventReceived = false
        var pauseAutoscrollEventReceived = false
        var resumeAutoscrollEventReceived = false
        var setInteractionEventReceived = false

        adaptor.subscribe(LoadBannerPlace) { loadEventReceived = true }
        adaptor.subscribe(ReloadBannerPlace) { reloadEventReceived = true }
        adaptor.subscribe(PreloadBannerPlace) { preloadEventReceived = true }
        adaptor.subscribe(ShowNext) { showNextEventReceived = true }
        adaptor.subscribe(ShowPrevious) { showPreviousEventReceived = true }
        adaptor.subscribe(ShowByIndex) { showByIndexEventReceived = true }
        adaptor.subscribe(PauseAutoscroll) { pauseAutoscrollEventReceived = true }
        adaptor.subscribe(ResumeAutoscroll) { resumeAutoscrollEventReceived = true }
        adaptor.subscribe(SetInteraction) { setInteractionEventReceived = true }

        adaptor.loadBannerPlace("test_place")
        adaptor.reloadBannerPlace("test_place")
        adaptor.preloadBannerPlace("test_place")
        adaptor.showNext("test_place")
        adaptor.showPrevious("test_place")
        adaptor.showByIndex("test_place", 0)
        adaptor.pauseAutoscroll("test_place")
        adaptor.resumeAutoscroll("test_place")
        adaptor.setInteraction("test_place", false)

        assertFalse(loadEventReceived)
        assertFalse(reloadEventReceived)
        assertFalse(preloadEventReceived)
        assertFalse(showNextEventReceived)
        assertFalse(showPreviousEventReceived)
        assertFalse(showByIndexEventReceived)
        assertFalse(pauseAutoscrollEventReceived)
        assertFalse(resumeAutoscrollEventReceived)
        assertFalse(setInteractionEventReceived)
    }

    @Test
    fun bannerPlaceManagerAdaptor_beforeSdkInit_emitsLoadAndPreloadErrors() {
        val binding = org.mockito.Mockito.mock(FlutterPlugin.FlutterPluginBinding::class.java)
        val messenger = FakeBinaryMessenger()
        org.mockito.Mockito.`when`(binding.binaryMessenger).thenReturn(messenger)

        val adaptor = IASBannerPlaceManagerAdaptor(binding)
        val loadErrors = mutableListOf<BannerPlaceLoadErrorPayload>()
        val preloadErrors = mutableListOf<String>()

        adaptor.subscribe(BannerPlaceLoadError) { loadErrors.add(it) }
        adaptor.subscribe(BannerPlacePreloadError) { preloadErrors.add(it) }

        adaptor.loadBannerPlace("test_place_1")
        adaptor.reloadBannerPlace("test_place_2")
        adaptor.preloadBannerPlace("test_place_3")

        assertEquals(2, loadErrors.size)
        assertEquals("test_place_1", loadErrors[0].placeId)
        assertEquals("InAppStory SDK is not initialized", loadErrors[0].message)
        assertEquals("test_place_2", loadErrors[1].placeId)
        assertEquals("InAppStory SDK is not initialized", loadErrors[1].message)

        assertEquals(1, preloadErrors.size)
        assertEquals("test_place_3", preloadErrors[0])
    }
}
