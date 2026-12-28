package com.inappstory.inappstory_plugin.adaptors

import IASGamesHostApi
import IASInAppMessagesHostApi
import IASOnboardingsHostApi
import IASSingleStoryHostApi
import InappstorySdkModuleHostApi
import android.util.Log
import com.inappstory.inappstory_plugin.callbacks.CallToActionCallbackAdaptor
import com.inappstory.inappstory_plugin.callbacks.ErrorCallbackAdaptor
import com.inappstory.inappstory_plugin.callbacks.IASLoggerImpl
import com.inappstory.inappstory_plugin.callbacks.InAppMessageCallbackAdaptor
import com.inappstory.inappstory_plugin.callbacks.InAppStoryCallbacksAdaptor
import com.inappstory.inappstory_plugin.runOnMainThread
import com.inappstory.inappstory_plugin.views.BannerPlaceholderStore
import com.inappstory.inappstory_plugin.views.BannerViewFactory
import com.inappstory.inappstory_plugin.views.IasVideoViewFactory
import com.inappstory.sdk.AppearanceManager
import com.inappstory.sdk.InAppStoryManager
import com.inappstory.sdk.InAppStoryManagerInit
import com.inappstory.sdk.core.IASCore
import com.inappstory.sdk.core.UseIASCoreCallback
import com.inappstory.sdk.externalapi.ExternalPlatforms
import com.inappstory.sdk.externalapi.InAppStoryAPI
import com.inappstory.sdk.lrudiskcache.CacheSize
import com.inappstory.sdk.network.models.RequestLocalParameters
import com.inappstory.sdk.stories.api.models.callbacks.OpenSessionCallback
import io.flutter.embedding.engine.plugins.FlutterPlugin
import java.util.Locale


class InappstorySdkModuleAdaptor(
    private val flutterPluginBinding: FlutterPlugin.FlutterPluginBinding,
    private val activityHolder: ActivityHolder,
) : InappstorySdkModuleHostApi {

    private val inAppStoryAPI = InAppStoryAPI()
    private val appearanceManager = AppearanceManager()
    private lateinit var appearanceManagerAdaptor: AppearanceManagerAdaptor
    lateinit var inAppStoryManager: InAppStoryManager
    private lateinit var iasManagerAdaptor: IASManagerAdaptor
    private lateinit var statManagerAdaptor: IASStatisticsManagerAdaptor

    private lateinit var inAppStoryCallbacks: InAppStoryCallbacksAdaptor
    private lateinit var inAppMessageCallbacks: InAppMessageCallbackAdaptor

    private lateinit var favorites: IASStoryListAdaptor
    private lateinit var singleStoryApi: IASSingleStoryAdaptor
    private lateinit var iasOnboardings: IASOnboardingsAdaptor

    private lateinit var iasGames: IASGamesAdaptor

    private lateinit var iasMessages: IASMessagesAdaptor

    private var feedListAdaptors: MutableList<IASStoryListAdaptor> = mutableListOf()

    private val bannerPlaceholderStore = BannerPlaceholderStore(flutterPluginBinding)

    private val bannerFactory = BannerViewFactory(
        flutterPluginBinding,
        appearanceManager,
        bannerPlaceholderStore,
    )

    init {
        flutterPluginBinding.platformViewRegistry.registerViewFactory(
            "banner-view",
            bannerFactory,
        )
        flutterPluginBinding.platformViewRegistry.registerViewFactory(
            "ias-video-view",
            IasVideoViewFactory(flutterPluginBinding.binaryMessenger),
        )

        IASInAppMessagesHostApi.setUp(
            flutterPluginBinding.binaryMessenger,
            object : IASInAppMessagesHostApi {
                override fun showById(
                    messageId: String,
                    token: String,
                    onlyPreloaded: Boolean,
                    bottomPadding: Double?
                ) {
                    Log.w("InAppStory", "showById called before initWith")
                }

                override fun showByIdWithTargeting(
                    messageId: String,
                    token: String,
                    onlyPreloaded: Boolean,
                    bottomPadding: Double?,
                    tags: List<String>?
                ) {
                    Log.w("InAppStory", "showByIdWithTargeting called before initWith")
                }

                override fun showByEvent(
                    event: String,
                    token: String,
                    onlyPreloaded: Boolean,
                    bottomPadding: Double?
                ) {
                    Log.w("InAppStory", "showByEvent called before initWith")
                }

                override fun showByEventWithTargeting(
                    event: String,
                    token: String,
                    onlyPreloaded: Boolean,
                    bottomPadding: Double?,
                    tags: List<String>?
                ) {
                    Log.w("InAppStory", "showByEventWithTargeting called before initWith")
                }

                override fun preloadMessages(
                    ids: List<String>?,
                    callback: (Result<Boolean>) -> Unit
                ) {
                    Log.w("InAppStory", "preloadMessages called before initWith")
                    callback(Result.success(false))
                }

                override fun cancelByToken(token: String): Boolean {
                    Log.w("InAppStory", "cancelByToken called before initWith")
                    return false
                }
            }
        )

        IASSingleStoryHostApi.setUp(
            flutterPluginBinding.binaryMessenger,
            object : IASSingleStoryHostApi {
                override fun showOnce(storyId: String, token: String) {
                    Log.w("InAppStory", "showOnce called before initWith")
                }

                override fun show(storyId: String, token: String) {
                    Log.w("InAppStory", "show story by id called before initWith")
                }

                override fun showWithTargeting(
                    storyId: String,
                    token: String,
                    tags: List<String>?
                ) {
                    Log.w("InAppStory", "show story with targeting called before initWith")
                }

                override fun cancelByToken(token: String): Boolean {
                    Log.w("InAppStory", "cancelByToken called before initWith")
                    return false
                }
            }
        )

        IASOnboardingsHostApi.setUp(
            flutterPluginBinding.binaryMessenger,
            object : IASOnboardingsHostApi {
                override fun show(
                    limit: Long,
                    feed: String,
                    token: String,
                    tags: List<String>
                ) {
                    Log.w("InAppStory", "show called before initWith")
                }

                override fun cancelByToken(token: String): Boolean {
                    Log.w("InAppStory", "cancelByToken called before initWith")
                    return false
                }
            }
        )

        IASGamesHostApi.setUp(
            flutterPluginBinding.binaryMessenger,
            object : IASGamesHostApi {
                override fun openGame(gameId: String) {
                    Log.w("InAppStory", "openGame called before initWith")
                }

                override fun closeGame() {
                    Log.w("InAppStory", "closeGame called before initWith")
                }

                override fun preloadGames() {
                    Log.w("InAppStory", "preloadGames called before initWith")
                }
            }
        )
    }

    override fun initWith(
        apiKey: String,
        userID: String,
        anonymous: Boolean,
        userSign: String?,
        languageCode: String?,
        languageRegion: String?,
        cacheSize: String?,
        tags: List<String>?,
        callback: (Result<Unit>) -> Unit
    ) {
        try {
            var locale: Locale? = null
            if (!languageCode.isNullOrEmpty() && !languageRegion.isNullOrEmpty()) {
                locale = Locale(languageCode, languageRegion)
            }
            inAppStoryAPI.setExternalPlatform(ExternalPlatforms.FLUTTER_SDK);
            feedListAdaptors.clear()

            val cacheSizeNative = when (cacheSize) {
                "small" -> CacheSize.SMALL
                "medium" -> CacheSize.MEDIUM
                "large" -> CacheSize.LARGE
                null -> CacheSize.MEDIUM
                else ->
                    CacheSize.MEDIUM
            }

            val tagsNative = tags?.let { ArrayList(it) }

            var callbackInvoked = false
            val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
            var timeoutRunnable: Runnable? = null

            fun onSdkReady() {
                if (callbackInvoked) return
                InAppStoryManager.useCore(object : UseIASCoreCallback() {
                    override fun use(core: IASCore) {
                        core.widgetViewModels().bannerPlaceViewModels().clear()
                        core.sessionManager().useOrOpenSession(object : OpenSessionCallback {
                            override fun onSuccess(sessionParameters: RequestLocalParameters?) {
                                if (callbackInvoked) return
                                callbackInvoked = true
                                timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                                flutterPluginBinding.runOnMainThread {
                                    callback(Result.success(Unit))
                                }
                            }

                            override fun onError() {
                                if (callbackInvoked) return
                                callbackInvoked = true
                                timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                                flutterPluginBinding.runOnMainThread {
                                    callback(Result.success(Unit))
                                }
                            }
                        })
                    }

                    override fun error() {
                        if (callbackInvoked) return
                        callbackInvoked = true
                        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
                        flutterPluginBinding.runOnMainThread {
                            callback(Result.success(Unit))
                        }
                    }
                })
            }

            val isReinit = InAppStoryManager.getInstance() != null

            val runnable = Runnable {
                if (!callbackInvoked) {
                    callbackInvoked = true
                    flutterPluginBinding.runOnMainThread {
                        callback(Result.success(Unit))
                    }
                }
            }
            timeoutRunnable = runnable
            mainHandler.postDelayed(runnable, 5000)

            if (anonymous) {
                inAppStoryManager = createAnonymousInAppStoryManager(
                    apiKey,
                    locale,
                    cacheSizeNative,
                    tagsNative,
                )
            } else {
                inAppStoryManager = inAppStoryAPI.inAppStoryManager.create(
                    apiKey,
                    userID,
                    userSign,
                    locale,
                    tagsNative,
                    null,
                    null,
                    null,
                    false,
                    true,
                    cacheSizeNative,
                    false,
                )
            }

            val iasStoryList = inAppStoryAPI.storyList

            favorites = IASFavoritesListAdaptor(
                flutterPluginBinding,
                appearanceManager,
                iasStoryList,
                inAppStoryAPI,
                activityHolder,
            )

            inAppStoryManager.setCallToActionCallback(
                CallToActionCallbackAdaptor(
                    flutterPluginBinding
                )
            )

            inAppStoryManager.setErrorCallback(
                ErrorCallbackAdaptor(flutterPluginBinding) { feed ->
                    feedListAdaptors
                        .filter { it.feed == feed }
                        .forEach { it.apiSubscriber.storiesUpdateFailure(feed, null) }
                }
            )

            iasManagerAdaptor =
                IASManagerAdaptor(flutterPluginBinding, inAppStoryAPI, inAppStoryManager)
            statManagerAdaptor = IASStatisticsManagerAdaptor(flutterPluginBinding, inAppStoryAPI)
            inAppStoryCallbacks =
                InAppStoryCallbacksAdaptor(
                    flutterPluginBinding,
                    inAppStoryAPI.callbacks
                ) { storyData ->
                    feedListAdaptors.forEach {
                        it.apiSubscriber.scrollToStory(storyData)
                    }
                }

            inAppMessageCallbacks =
                InAppMessageCallbackAdaptor(flutterPluginBinding, inAppStoryManager)

            appearanceManagerAdaptor =
                AppearanceManagerAdaptor(
                    flutterPluginBinding,
                    appearanceManager,
                    activityHolder,
                    bannerPlaceholderStore,
                )

            singleStoryApi = IASSingleStoryAdaptor(
                flutterPluginBinding,
                appearanceManager,
                inAppStoryManager,
                inAppStoryAPI.singleStory,
                activityHolder,
            )

            iasOnboardings =
                IASOnboardingsAdaptor(
                    flutterPluginBinding,
                    appearanceManager,
                    activityHolder,
                )

            iasMessages = IASMessagesAdaptor(
                flutterPluginBinding,
                inAppStoryAPI.inAppMessage,
                inAppStoryManager,
                activityHolder
            )

            iasGames = IASGamesAdaptor(flutterPluginBinding, activityHolder, inAppStoryAPI.games)

            bannerFactory.setInAppStoryManager(inAppStoryManager)

            InAppStoryManager.logger = IASLoggerImpl(flutterPluginBinding);

            if (isReinit) {
                if (inAppStoryManager.isInitialized) {
                    onSdkReady()
                } else {
                    inAppStoryManager.initCallback(object : InAppStoryManagerInit {
                        override fun onComplete() {
                            inAppStoryManager.initCallback(null)
                            flutterPluginBinding.runOnMainThread {
                                onSdkReady()
                            }
                        }
                    })
                }
            } else {
                onSdkReady()
            }
        } catch (throwable: Throwable) {
            callback(Result.failure(throwable))
        }
    }

    override fun createListAdaptor(feed: String, uniqueId: String) {
        val iasStoryList = inAppStoryAPI.storyList

        val newFeed = IASStoryListAdaptor(
            flutterPluginBinding,
            appearanceManager,
            iasStoryList,
            inAppStoryAPI,
            activityHolder,
            feed = feed,
            uniqueId = uniqueId
        )
        feedListAdaptors.add(newFeed)
    }


    override fun removeListAdaptor(feed: String, uniqueId: String) {
        val iterator = feedListAdaptors.iterator()
        while (iterator.hasNext()) {
            val adaptor = iterator.next()
            if (adaptor.uniqueId == uniqueId) {
                adaptor.dispose()
                iterator.remove()
            }
        }
    }

    override fun isInitialized(): Boolean {
        return InAppStoryManager.getInstance()?.isInitialized == true
    }

    private fun createAnonymousInAppStoryManager(
        apiKey: String?,
        lang: Locale?,
        cacheSize: Int?,
        tags: ArrayList<String>?,
    ): InAppStoryManager {
        var builder = InAppStoryManager.Builder()
        builder.lang(Locale.getDefault())

        if (lang != null) {
            builder = builder.lang(lang)
        }

        if (cacheSize != null) {
            builder = builder.cacheSize(cacheSize)
        }

        if (tags != null) {
            builder = builder.tags(tags)
        }

        builder = builder.gameDemoMode(false)

        return builder.apiKey(apiKey).anonymous(true).create()
    }
}