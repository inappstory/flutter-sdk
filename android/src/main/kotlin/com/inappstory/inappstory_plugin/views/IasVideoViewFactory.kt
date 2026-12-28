package com.inappstory.inappstory_plugin.views

import android.content.Context
import android.graphics.Color
import android.graphics.SurfaceTexture
import android.view.View
import android.widget.FrameLayout
import com.inappstory.sdk.stories.ui.video.VideoPlayer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class IasVideoViewFactory(
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as? Map<*, *>
        val path = params?.get("path") as? String
            ?: throw IllegalArgumentException("Video path is required")
        val backgroundColor = (params["backgroundColor"] as? Number)?.toInt()
            ?: Color.TRANSPARENT

        return IasVideoPlatformView(context, viewId, path, backgroundColor, messenger)
    }
}

private class IasVideoPlatformView(
    context: Context,
    viewId: Int,
    private val path: String,
    backgroundColor: Int,
    messenger: BinaryMessenger,
) : PlatformView, MethodChannel.MethodCallHandler {
    private val container = FrameLayout(context).apply {
        setBackgroundColor(backgroundColor)
    }
    private val channel = MethodChannel(messenger, "ias-video-view/$viewId")
    private var player: StoryVideoPlayer? = null
    private var shouldPlay = false

    init {
        channel.setMethodCallHandler(this)
    }

    override fun getView(): View = container

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> {
                shouldPlay = true
                startPlayback()
                result.success(null)
            }
            "pause" -> {
                shouldPlay = false
                player?.takeIf { it.hasFrame }?.pausePlay()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    override fun dispose() {
        channel.setMethodCallHandler(null)
        val videoPlayer = player
        player = null
        videoPlayer?.destroy()
    }

    private fun startPlayback() {
        val videoPlayer = player
        if (videoPlayer != null) {
            if (videoPlayer.hasFrame) videoPlayer.startPlay()
        } else {
            val newPlayer = StoryVideoPlayer(container.context) { hasFrame ->
                if (player != null) {
                    if (hasFrame && !shouldPlay) player?.pausePlay()
                    channel.invokeMethod("frameAvailable", hasFrame)
                }
            }
            player = newPlayer
            container.addView(
                newPlayer,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                ),
            )
            newPlayer.loadVideo(path)
        }
    }
}

private class StoryVideoPlayer(
    context: Context,
    private val onFrameChanged: (Boolean) -> Unit,
) : VideoPlayer(context) {
    var hasFrame = false
        private set

    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {
        super.onSurfaceTextureUpdated(surface)
        if (!hasFrame) {
            hasFrame = true
            onFrameChanged(true)
        }
    }

    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
        if (hasFrame) {
            hasFrame = false
            onFrameChanged(false)
        }
        return super.onSurfaceTextureDestroyed(surface)
    }
}
