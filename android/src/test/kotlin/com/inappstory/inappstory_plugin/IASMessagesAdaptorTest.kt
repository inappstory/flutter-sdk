package com.inappstory.inappstory_plugin

import android.app.Activity
import com.inappstory.inappstory_plugin.adaptors.ActivityHolder
import com.inappstory.inappstory_plugin.adaptors.IASMessagesAdaptor
import com.inappstory.inappstory_plugin.adaptors.buildInAppMessageOpenSettingsById
import com.inappstory.sdk.InAppStoryManager
import com.inappstory.sdk.externalapi.inappmessage.IASInAppMessageExternalAPI
import com.inappstory.sdk.inappmessage.InAppMessageLoadCallback
import com.inappstory.sdk.inappmessage.InAppMessagePreloadSettings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue
import org.mockito.ArgumentCaptor
import org.mockito.Mockito

class IASMessagesAdaptorTest {
    @Test
    fun givenAliasAndTargeting_whenBuildingSettings_thenKeepsAliasAndTargeting() {
        val settings = buildInAppMessageOpenSettingsById(
            messageId = "welcome_offer",
            onlyPreloaded = true,
            tags = listOf("promo"),
            useTargeting = true,
        )

        assertEquals("welcome_offer", settings.id())
        assertTrue(settings.hasTargeting())
        assertEquals(listOf("promo"), settings.tags())
        assertTrue(settings.showOnlyIfLoaded())
    }

    @Test
    fun givenIds_whenPreloading_thenForwardsIdsToNativeSettings() {
        val binding = Mockito.mock(FlutterPlugin.FlutterPluginBinding::class.java)
        Mockito.`when`(binding.binaryMessenger).thenReturn(FakeBinaryMessenger())
        val iasMessages =
            Mockito.mock(IASInAppMessageExternalAPI::class.java)
        val iasManager = Mockito.mock(InAppStoryManager::class.java)
        val activityHolder = object : ActivityHolder {
            override val activity: Activity? = null
        }
        val adaptor =
            IASMessagesAdaptor(binding, iasMessages, iasManager, activityHolder)

        adaptor.preloadMessages(listOf("welcome_offer", "summer_sale")) {}

        val settingsCaptor =
            ArgumentCaptor.forClass(InAppMessagePreloadSettings::class.java)
        val callbackCaptor =
            ArgumentCaptor.forClass(InAppMessageLoadCallback::class.java)
        Mockito.verify(iasMessages).preload(
            settingsCaptor.capture(),
            callbackCaptor.capture(),
        )
        assertEquals(
            listOf("welcome_offer", "summer_sale"),
            settingsCaptor.value.inAppMessageIds(),
        )
    }
}
