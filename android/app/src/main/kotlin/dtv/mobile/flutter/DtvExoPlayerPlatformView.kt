package dtv.mobile.flutter

import android.content.Context
import android.net.Uri
import android.view.LayoutInflater
import android.view.View
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

class DtvExoPlayerViewFactory(
  private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
  override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
    @Suppress("UNCHECKED_CAST")
    val params = args as? Map<String, Any?> ?: emptyMap()
    return DtvExoPlayerPlatformView(context, messenger, viewId, params)
  }
}

class DtvExoPlayerPlatformView(
  private val context: Context,
  messenger: BinaryMessenger,
  viewId: Int,
  creationParams: Map<String, Any?>,
) : PlatformView, MethodChannel.MethodCallHandler {

  private val channel = MethodChannel(messenger, "dtv.mobile/exo_player_$viewId")
  private val playerView: PlayerView = LayoutInflater.from(context)
    .inflate(R.layout.dtv_exo_player_view, null) as PlayerView

  private var player: ExoPlayer? = null
  private var currentUrl: String = (creationParams["url"] as? String).orEmpty()
  private var zoomToFill: Boolean = (creationParams["zoomToFill"] as? Boolean) ?: false
  private var isMuted: Boolean = (creationParams["muted"] as? Boolean) ?: false
  private var retriedHttpForUrl: String? = null

  init {
    channel.setMethodCallHandler(this)
    playerView.useController = false
    playerView.controllerAutoShow = false
    playerView.keepScreenOn = true
    applyResizeMode()
    if (currentUrl.isNotBlank()) {
      loadUrl(currentUrl)
    }
  }

  private fun applyResizeMode() {
    playerView.resizeMode = if (zoomToFill) {
      AspectRatioFrameLayout.RESIZE_MODE_ZOOM
    } else {
      AspectRatioFrameLayout.RESIZE_MODE_FIT
    }
  }

  private fun buildHeaders(url: String): Map<String, String> = buildMap {
    put(
      "User-Agent",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36",
    )
    val lower = url.lowercase()
    when {
      "huya" in lower -> put("Referer", "https://www.huya.com/")
      "bilibili" in lower -> put("Referer", "https://live.bilibili.com/")
      "douyin" in lower -> put("Referer", "https://live.douyin.com/")
      "douyu" in lower -> put("Referer", "https://www.douyu.com/")
    }
  }

  private fun releasePlayer() {
    player?.let {
      runCatching { it.release() }
    }
    player = null
    playerView.player = null
  }

  private fun loadUrl(url: String) {
    currentUrl = url
    releasePlayer()
    if (url.isBlank()) return

    val httpFactory = DefaultHttpDataSource.Factory()
      .setAllowCrossProtocolRedirects(true)
      .setDefaultRequestProperties(buildHeaders(url))

    val exo = ExoPlayer.Builder(context)
      .setMediaSourceFactory(DefaultMediaSourceFactory(context).setDataSourceFactory(httpFactory))
      .build()

    exo.volume = if (isMuted) 0f else 1f
    exo.addListener(object : Player.Listener {
      override fun onPlaybackStateChanged(playbackState: Int) {
        when (playbackState) {
          Player.STATE_BUFFERING -> channel.invokeMethod("onBuffering", true)
          Player.STATE_READY -> {
            channel.invokeMethod("onBuffering", false)
            channel.invokeMethod("onPlaying", exo.isPlaying)
          }
          Player.STATE_ENDED -> channel.invokeMethod("onBuffering", false)
          else -> Unit
        }
      }

      override fun onIsPlayingChanged(isPlaying: Boolean) {
        channel.invokeMethod("onPlaying", isPlaying)
      }

      override fun onVideoSizeChanged(videoSize: VideoSize) {
        reportVideoSize(videoSize)
      }

      override fun onRenderedFirstFrame() {
        reportVideoSize(exo.videoSize)
        channel.invokeMethod("onFirstFrame", null)
      }

      override fun onPlayerError(error: PlaybackException) {
        if (error.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW) {
          runCatching {
            exo.seekToDefaultPosition()
            exo.prepare()
          }
          return
        }

        val causeMsg = generateSequence(error.cause) { it.cause }
          .mapNotNull { it.message }
          .firstOrNull { it.contains("Invalid input to toASCII") }

        if (causeMsg != null && url.startsWith("https://") && retriedHttpForUrl != url) {
          retriedHttpForUrl = url
          val httpUrl = url.replaceFirst("https://", "http://")
          loadUrl(httpUrl)
          return
        }

        channel.invokeMethod("onBuffering", false)
        channel.invokeMethod("onError", error.message ?: "播放器错误: ${error.errorCodeName}")
      }
    })

    exo.setMediaItem(MediaItem.fromUri(Uri.parse(url)))
    exo.playWhenReady = true
    exo.prepare()

    player = exo
    playerView.player = exo
  }

  private fun reportVideoSize(videoSize: VideoSize) {
    val rawW = videoSize.width
    val rawH = videoSize.height
    val rotation = videoSize.unappliedRotationDegrees
    val pixelRatio = videoSize.pixelWidthHeightRatio
    val (w, h) = if (rotation == 90 || rotation == 270) rawH to rawW else rawW to rawH
    if (w > 0 && h > 0) {
      val aspect = (w.toDouble() * pixelRatio.toDouble()) / h.toDouble()
      channel.invokeMethod("onVideoAspectRatio", aspect)
    }
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      "setUrl" -> {
        val url = call.argument<String>("url").orEmpty()
        retriedHttpForUrl = null
        loadUrl(url)
        result.success(null)
      }
      "setZoomToFill" -> {
        zoomToFill = call.argument<Boolean>("zoomToFill") ?: false
        applyResizeMode()
        result.success(null)
      }
      "setMuted" -> {
        isMuted = call.argument<Boolean>("muted") ?: false
        player?.volume = if (isMuted) 0f else 1f
        result.success(null)
      }
      "reload" -> {
        retriedHttpForUrl = null
        loadUrl(currentUrl)
        result.success(null)
      }
      "pause" -> {
        player?.playWhenReady = false
        result.success(null)
      }
      "play" -> {
        player?.playWhenReady = true
        result.success(null)
      }
      else -> result.notImplemented()
    }
  }

  override fun getView(): View = playerView

  override fun dispose() {
    channel.setMethodCallHandler(null)
    releasePlayer()
  }
}
