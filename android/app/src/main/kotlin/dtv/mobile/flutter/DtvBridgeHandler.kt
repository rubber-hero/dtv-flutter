package dtv.mobile.flutter

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.os.Build
import android.view.WindowInsets
import android.view.WindowInsetsController
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.journeyapps.barcodescanner.ScanContract
import com.journeyapps.barcodescanner.ScanOptions
import dtv.mobile.model.Platform
import dtv.mobile.model.Streamer
import dtv.mobile.repo.DanmakuEvent
import dtv.mobile.repo.android.AndroidDtvRepository
import dtv.mobile.state.AppState
import dtv.mobile.state.PlaybackPreference
import dtv.mobile.state.SimpleModeEntry
import dtv.mobile.state.SubscribedPartition
import dtv.mobile.state.SubscriptionStoreAndroid
import dtv.mobile.state.ThemeMode
import dtv.mobile.sync.AndroidLanSyncController
import dtv.mobile.sync.LanSyncClient
import dtv.mobile.sync.applyIncrementalLanSyncImport
import dtv.mobile.sync.buildMobileLanSyncPayload
import dtv.mobile.sync.normalizeImportTarget
import dtv.mobile.ui.system.PortraitCaptureActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class DtvBridgeHandler(
  private val activity: Activity,
  messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

  companion object {
    const val METHOD_CHANNEL = "dtv.mobile/core"
    const val DANMAKU_EVENT_CHANNEL = "dtv.mobile/danmaku"
    const val REQ_BILIBILI_LOGIN = 4101
    const val REQ_CAMERA_PERMISSION = 4102
    const val REQ_QR_SCAN = 4103
  }

  private val appContext: Context = activity.applicationContext
  private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
  private val repo = AndroidDtvRepository(appContext)
  private val store = SubscriptionStoreAndroid(appContext)
  private val appState = AppState(repo = repo, subscriptionStore = store)
  private val lanSyncController = AndroidLanSyncController(appContext)

  private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
  private val danmakuChannel = EventChannel(messenger, DANMAKU_EVENT_CHANNEL)
  private var danmakuJob: Job? = null

  private var pendingBilibiliLoginResult: MethodChannel.Result? = null
  private var pendingQrScanResult: MethodChannel.Result? = null

  init {
    methodChannel.setMethodCallHandler(this)
    danmakuChannel.setStreamHandler(this)
  }

  fun dispose() {
    danmakuJob?.cancel()
    methodChannel.setMethodCallHandler(null)
    danmakuChannel.setStreamHandler(null)
    scope.cancel()
  }

  private fun parsePlatform(raw: String?): Platform {
    return when (raw?.trim()?.lowercase()) {
      "douyu" -> Platform.Douyu
      "huya" -> Platform.Huya
      "douyin" -> Platform.Douyin
      "bilibili" -> Platform.Bilibili
      else -> Platform.Custom
    }
  }

  private fun platformToString(platform: Platform?): String? = when (platform) {
    Platform.Douyu -> "douyu"
    Platform.Huya -> "huya"
    Platform.Douyin -> "douyin"
    Platform.Bilibili -> "bilibili"
    Platform.Custom -> "custom"
    null -> null
  }

  private fun streamerToMap(s: Streamer): Map<String, Any?> = mapOf(
    "platform" to (platformToString(s.platform) ?: "custom"),
    "roomId" to s.roomId,
    "name" to s.name,
    "title" to s.title,
    "viewerText" to s.viewerText,
    "avatarUrl" to s.avatarUrl,
    "coverUrl" to s.coverUrl,
    "isLive" to s.isLive,
  )

  private fun mapToStreamer(map: Map<*, *>): Streamer = Streamer(
    platform = parsePlatform(map["platform"] as? String),
    roomId = (map["roomId"] as? String).orEmpty(),
    name = (map["name"] as? String).orEmpty(),
    title = (map["title"] as? String).orEmpty(),
    viewerText = (map["viewerText"] as? String).orEmpty(),
    avatarUrl = map["avatarUrl"] as? String,
    coverUrl = map["coverUrl"] as? String,
    isLive = (map["isLive"] as? Boolean) ?: true,
  )

  private fun partitionToMap(p: SubscribedPartition): Map<String, Any?> = mapOf(
    "id" to p.id,
    "name" to p.name,
    "platform" to platformToString(p.platform),
  )

  private fun mapToPartition(map: Map<*, *>): SubscribedPartition = SubscribedPartition(
    id = (map["id"] as? String).orEmpty(),
    name = (map["name"] as? String).orEmpty(),
    platform = (map["platform"] as? String)?.let { parsePlatform(it) },
  )

  private fun danmakuEventToMap(e: DanmakuEvent): Map<String, Any?> = mapOf(
    "platform" to (platformToString(e.platform) ?: "custom"),
    "roomId" to e.roomId,
    "phase" to e.phase.name,
    "attempt" to e.attempt,
    "retryAfterMs" to e.retryAfterMs,
    "failure" to e.failure?.name,
    "message" to e.message?.let { m ->
      mapOf(
        "roomId" to m.roomId,
        "user" to m.user,
        "content" to m.content,
        "userLevel" to m.userLevel,
        "fansClubLevel" to m.fansClubLevel,
        "color" to m.color,
        "displayId" to m.displayId,
      )
    },
  )

  private fun launchAsync(result: MethodChannel.Result, block: suspend () -> Any?) {
    scope.launch {
      try {
        val value = block()
        withContext(Dispatchers.Main) { result.success(value) }
      } catch (t: Throwable) {
        withContext(Dispatchers.Main) {
          result.error("DTV_ERROR", t.message ?: t.toString(), null)
        }
      }
    }
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    when (call.method) {
      // --- Categories ---
      "fetchDouyuCategories" -> launchAsync(result) {
        val cats = repo.fetchDouyuCategories()
        cats.cate1List.map { c1 ->
          mapOf(
            "id" to c1.id,
            "name" to c1.name,
            "cate2List" to c1.cate2List.map { c2 ->
              mapOf(
                "id" to c2.id,
                "name" to c2.name,
                "shortName" to c2.shortName,
                "iconUrl" to c2.iconUrl,
              )
            },
          )
        }
      }

      "fetchDouyuThreeCate" -> launchAsync(result) {
        val cate2Id = call.argument<String>("cate2Id").orEmpty()
        repo.fetchDouyuThreeCate(cate2Id).map { c3 ->
          mapOf("id" to c3.id, "name" to c3.name, "iconUrl" to c3.iconUrl)
        }
      }

      "fetchHuyaCategories" -> launchAsync(result) {
        repo.fetchHuyaCategories().map { c1 ->
          mapOf(
            "name" to c1.name,
            "href" to c1.href,
            "cate2List" to c1.cate2List.map { c2 ->
              mapOf("gid" to c2.gid, "name" to c2.name, "href" to c2.href)
            },
          )
        }
      }

      "fetchBilibiliCategories" -> launchAsync(result) {
        repo.fetchBilibiliCategories().map { c1 ->
          mapOf(
            "parentAreaId" to c1.parentAreaId,
            "name" to c1.name,
            "href" to c1.href,
            "cate2List" to c1.cate2List.map { c2 ->
              mapOf(
                "areaId" to c2.areaId,
                "parentAreaId" to c2.parentAreaId,
                "name" to c2.name,
                "href" to c2.href,
              )
            },
          )
        }
      }

      "fetchDouyinCategories" -> launchAsync(result) {
        repo.fetchDouyinCategories().map { c1 ->
          mapOf(
            "name" to c1.name,
            "href" to c1.href,
            "cate2List" to c1.cate2List.map { c2 ->
              mapOf(
                "partition" to c2.partition,
                "partitionType" to c2.partitionType,
                "name" to c2.name,
                "href" to c2.href,
              )
            },
          )
        }
      }

      // --- Live Lists ---
      "fetchDouyuLiveListByCate2" -> launchAsync(result) {
        val cate2Id = call.argument<String>("cate2Id").orEmpty()
        val offset = call.argument<Int>("offset") ?: 0
        val limit = call.argument<Int>("limit") ?: 20
        val res = repo.fetchDouyuLiveListByCate2(cate2Id, offset, limit)
        mapOf("items" to res.items.map(::streamerToMap), "total" to res.total)
      }

      "fetchDouyuLiveListByCate3" -> launchAsync(result) {
        val cate3Id = call.argument<String>("cate3Id").orEmpty()
        val page = call.argument<Int>("page") ?: 1
        val limit = call.argument<Int>("limit") ?: 20
        val res = repo.fetchDouyuLiveListByCate3(cate3Id, page, limit)
        mapOf("items" to res.items.map(::streamerToMap), "total" to res.total)
      }

      "fetchHuyaLiveList" -> launchAsync(result) {
        val gid = call.argument<String>("gid").orEmpty()
        val page = call.argument<Int>("page") ?: 1
        val limit = call.argument<Int>("limit") ?: 20
        val res = repo.fetchHuyaLiveList(gid, page, limit)
        mapOf("items" to res.items.map(::streamerToMap), "total" to res.total)
      }

      "fetchDouyinPartitionLiveList" -> launchAsync(result) {
        val partition = call.argument<String>("partition").orEmpty()
        val partitionType = call.argument<String>("partitionType").orEmpty()
        val offset = call.argument<Int>("offset") ?: 0
        val limit = call.argument<Int>("limit") ?: 20
        val msToken = call.argument<String>("msToken").orEmpty()
        val res = repo.fetchDouyinPartitionLiveList(partition, partitionType, offset, limit, msToken)
        mapOf("items" to res.items.map(::streamerToMap), "total" to res.total)
      }

      "fetchBilibiliLiveList" -> launchAsync(result) {
        val parentAreaId = call.argument<Int>("parentAreaId") ?: 0
        val areaId = call.argument<Int>("areaId") ?: 0
        val page = call.argument<Int>("page") ?: 1
        val pageSize = call.argument<Int>("pageSize") ?: 20
        val res = repo.fetchBilibiliLiveList(parentAreaId, areaId, page, pageSize)
        mapOf("items" to res.items.map(::streamerToMap), "total" to res.total)
      }

      // --- Search & Status ---
      "searchAnchors" -> launchAsync(result) {
        val platform = parsePlatform(call.argument<String>("platform"))
        val keyword = call.argument<String>("keyword").orEmpty()
        repo.searchAnchors(platform, keyword).map(::streamerToMap)
      }

      "fetchLiveStatus" -> launchAsync(result) {
        val map = call.argument<Map<*, *>>("streamer") ?: error("Missing streamer")
        repo.fetchLiveStatus(mapToStreamer(map))
      }

      "fetchFollowedStreamerSnapshot" -> launchAsync(result) {
        val map = call.argument<Map<*, *>>("streamer") ?: error("Missing streamer")
        repo.fetchFollowedStreamerSnapshot(mapToStreamer(map))?.let(::streamerToMap)
      }

      // --- Playback ---
      "fetchPlaybackOptions" -> launchAsync(result) {
        val platform = parsePlatform(call.argument<String>("platform"))
        val roomId = call.argument<String>("roomId").orEmpty()
        val options = repo.fetchPlaybackOptions(platform, roomId)
        mapOf(
          "defaultLineId" to options.defaultLineId,
          "defaultQualityId" to options.defaultQualityId,
          "lines" to options.lines.map { line ->
            mapOf(
              "id" to line.id,
              "label" to line.label,
              "qualities" to line.qualities.map { q ->
                mapOf("id" to q.id, "label" to q.label)
              },
            )
          },
        )
      }

      "resolvePlayback" -> launchAsync(result) {
        val platform = parsePlatform(call.argument<String>("platform"))
        val roomId = call.argument<String>("roomId").orEmpty()
        val qualityId = call.argument<String>("qualityId")
        val lineId = call.argument<String>("lineId")
        val resolved = repo.resolvePlayback(platform, roomId, qualityId, lineId)
        mapOf(
          "url" to resolved.url,
          "qualityId" to resolved.qualityId,
          "lineId" to resolved.lineId,
        )
      }

      // --- Bilibili Auth ---
      "getBilibiliCookie" -> launchAsync(result) {
        repo.getBilibiliCookie()
      }

      "mergeBilibiliCookie" -> launchAsync(result) {
        val cookie = call.argument<String>("cookie").orEmpty()
        repo.mergeBilibiliCookie(cookie)
        true
      }

      "clearBilibiliCookie" -> launchAsync(result) {
        repo.clearBilibiliCookie()
        true
      }

      "openBilibiliWebLogin" -> {
        if (pendingBilibiliLoginResult != null) {
          result.error("BUSY", "Login already in progress", null)
          return
        }
        pendingBilibiliLoginResult = result
        val intent = Intent(activity, BilibiliLoginActivity::class.java)
        activity.startActivityForResult(intent, REQ_BILIBILI_LOGIN)
      }

      // --- Persistence (reusing native SharedPreferences store) ---
      "loadAllState" -> launchAsync(result) {
        appState.reloadFromStore()
        val uiPrefs = appContext.getSharedPreferences("dtv_flutter_ui", Context.MODE_PRIVATE)
        mapOf(
          "themeMode" to store.loadThemeMode().name,
          "seedColorId" to (uiPrefs.getString("seed_color_id", "green") ?: "green"),
          "followedStreamers" to store.loadFollowedStreamers().map(::streamerToMap),
          "pinnedKeys" to store.loadPinnedFollowedStreamerKeys(),
          "subscribedPartitions" to store.loadSubscribedPartitions().map(::partitionToMap),
          "danmuBlockKeywords" to store.loadDanmuBlockKeywords(),
          "landscapeDanmakuFontScale" to store.loadLandscapeDanmakuFontScale().toDouble(),
          "danmakuFontScale" to store.loadDanmakuFontScale().toDouble(),
          "danmakuOpacity" to store.loadDanmakuOpacity().toDouble(),
          "danmakuAreaFraction" to store.loadDanmakuAreaFraction().toDouble(),
          "simpleModeByPlatform" to store.loadSimpleModeByPlatform().associate {
            (platformToString(it.platform) ?: "custom") to it.enabled
          },
          "playbackPreferences" to store.loadPlaybackPreferences().map {
            mapOf(
              "platform" to (platformToString(it.platform) ?: "custom"),
              "roomId" to it.roomId,
              "qualityId" to it.qualityId,
              "lineId" to it.lineId,
            )
          },
        )
      }

      "saveThemeMode" -> launchAsync(result) {
        val raw = call.argument<String>("themeMode") ?: "System"
        val mode = runCatching { ThemeMode.valueOf(raw) }.getOrElse { ThemeMode.System }
        store.saveThemeMode(mode)
        true
      }

      "saveSeedColor" -> launchAsync(result) {
        val id = call.argument<String>("seedColorId") ?: "green"
        appContext.getSharedPreferences("dtv_flutter_ui", Context.MODE_PRIVATE)
          .edit()
          .putString("seed_color_id", id)
          .apply()
        true
      }

      "saveFollowedStreamers" -> launchAsync(result) {
        val list = call.argument<List<*>>("items").orEmpty()
          .mapNotNull { it as? Map<*, *> }
          .map(::mapToStreamer)
        store.saveFollowedStreamers(list)
        appState.reloadFromStore()
        true
      }

      "savePinnedKeys" -> launchAsync(result) {
        val keys = call.argument<List<*>>("keys").orEmpty().mapNotNull { it as? String }
        store.savePinnedFollowedStreamerKeys(keys)
        appState.reloadFromStore()
        true
      }

      "saveSubscribedPartitions" -> launchAsync(result) {
        val list = call.argument<List<*>>("items").orEmpty()
          .mapNotNull { it as? Map<*, *> }
          .map(::mapToPartition)
        store.saveSubscribedPartitions(list)
        appState.reloadFromStore()
        true
      }

      "saveDanmuBlockKeywords" -> launchAsync(result) {
        val keywords = call.argument<List<*>>("keywords").orEmpty().mapNotNull { it as? String }
        store.saveDanmuBlockKeywords(keywords)
        appState.reloadFromStore()
        true
      }

      "saveDanmakuSettings" -> launchAsync(result) {
        call.argument<Double>("landscapeFontScale")?.let { store.saveLandscapeDanmakuFontScale(it.toFloat()) }
        call.argument<Double>("fontScale")?.let { store.saveDanmakuFontScale(it.toFloat()) }
        call.argument<Double>("opacity")?.let { store.saveDanmakuOpacity(it.toFloat()) }
        call.argument<Double>("areaFraction")?.let { store.saveDanmakuAreaFraction(it.toFloat()) }
        true
      }

      "saveSimpleModeByPlatform" -> launchAsync(result) {
        val map = call.argument<Map<*, *>>("map").orEmpty()
        val entries = map.entries.mapNotNull { (k, v) ->
          val p = (k as? String)?.let(::parsePlatform) ?: return@mapNotNull null
          val enabled = v as? Boolean ?: false
          SimpleModeEntry(platform = p, enabled = enabled)
        }
        store.saveSimpleModeByPlatform(entries)
        true
      }

      "savePlaybackPreferences" -> launchAsync(result) {
        val items = call.argument<List<*>>("items").orEmpty()
          .mapNotNull { it as? Map<*, *> }
          .map {
            PlaybackPreference(
              platform = parsePlatform(it["platform"] as? String),
              roomId = it["roomId"] as? String,
              qualityId = it["qualityId"] as? String,
              lineId = it["lineId"] as? String,
            )
          }
        store.savePlaybackPreferences(items)
        true
      }

      // --- LAN Sync ---
      "startLanSyncServer" -> launchAsync(result) {
        appState.reloadFromStore()
        val payload = buildMobileLanSyncPayload(appState, appVersion = "1.0.0-flutter")
        val info = lanSyncController.startServer(payload)
        mapOf("port" to info.port, "hosts" to info.hosts, "token" to info.token)
      }

      "stopLanSyncServer" -> launchAsync(result) {
        lanSyncController.stopServer()
        true
      }

      "getLanSyncServerStatus" -> launchAsync(result) {
        lanSyncController.serverStatus()?.let { info ->
          mapOf("port" to info.port, "hosts" to info.hosts, "token" to info.token)
        }
      }

      "discoverLanSyncPeers" -> launchAsync(result) {
        val timeoutMs = (call.argument<Int>("timeoutMs") ?: 1800).toLong()
        lanSyncController.discoverPeers(timeoutMs).map { peer ->
          mapOf(
            "name" to peer.name,
            "host" to peer.host,
            "port" to peer.port,
            "token" to peer.token,
            "baseUrl" to peer.baseUrl,
          )
        }
      }

      "fetchLanSyncManifest" -> launchAsync(result) {
        val input = call.argument<String>("input").orEmpty()
        val (baseUrl, token) = normalizeImportTarget(input)
        val manifest = LanSyncClient.fetchManifest(baseUrl, token)
        mapOf(
          "baseUrl" to baseUrl,
          "token" to token,
          "exportedAt" to manifest.exportedAt,
          "client" to manifest.source.client,
          "appVersion" to manifest.source.appVersion,
          "followedStreamers" to manifest.summary.followedStreamers,
          "customCategories" to manifest.summary.customCategories,
          "totalBytes" to manifest.summary.totalBytes,
        )
      }

      "importLanSyncFromUrl" -> launchAsync(result) {
        val input = call.argument<String>("input").orEmpty()
        val (baseUrl, token) = normalizeImportTarget(input)
        val payload = LanSyncClient.fetchPayload(baseUrl, token)
        appState.reloadFromStore()
        val imported = applyIncrementalLanSyncImport(appState, payload)
        mapOf(
          "addedFollowedStreamers" to imported.addedFollowedStreamers,
          "addedSubscribedPartitions" to imported.addedSubscribedPartitions,
          "addedDanmuBlockKeywords" to imported.addedDanmuBlockKeywords,
          "skippedPartitions" to imported.skippedPartitions,
        )
      }

      "scanQrCode" -> {
        if (pendingQrScanResult != null) {
          result.error("BUSY", "QR scan already in progress", null)
          return
        }
        pendingQrScanResult = result
        if (ContextCompat.checkSelfPermission(activity, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
          launchQrScanner()
        } else {
          ActivityCompat.requestPermissions(activity, arrayOf(Manifest.permission.CAMERA), REQ_CAMERA_PERMISSION)
        }
      }

      // --- System Controls (Fullscreen, Brightness, Volume) ---
      "setFullscreen" -> {
        val enabled = call.argument<Boolean>("enabled") ?: false
        activity.runOnUiThread {
          applyFullscreen(enabled)
          result.success(null)
        }
      }

      "getWindowBrightness" -> {
        val current = activity.window.attributes.screenBrightness
        result.success(if (current < 0f) 0.5 else current.toDouble())
      }

      "setWindowBrightness" -> {
        val value = (call.argument<Double>("value") ?: 0.5).coerceIn(0.02, 1.0).toFloat()
        activity.runOnUiThread {
          val lp = activity.window.attributes
          lp.screenBrightness = value
          activity.window.attributes = lp
          result.success(null)
        }
      }

      "getVolume" -> {
        val am = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val cur = am.getStreamVolume(AudioManager.STREAM_MUSIC)
        result.success(cur.toDouble() / max.toDouble())
      }

      "setVolume" -> {
        val fraction = (call.argument<Double>("value") ?: 0.5).coerceIn(0.0, 1.0)
        val am = appContext.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
        val target = (fraction * max).toInt().coerceIn(0, max)
        am.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
        result.success(target.toDouble() / max.toDouble())
      }

      else -> result.notImplemented()
    }
  }

  private fun applyFullscreen(enabled: Boolean) {
    val window = activity.window
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      val controller = window.insetsController ?: return
      if (enabled) {
        controller.hide(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
        controller.systemBarsBehavior = WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
      } else {
        controller.show(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
      }
    } else {
      @Suppress("DEPRECATION")
      window.decorView.systemUiVisibility = if (enabled) {
        (android.view.View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
          or android.view.View.SYSTEM_UI_FLAG_FULLSCREEN
          or android.view.View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
          or android.view.View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
          or android.view.View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
          or android.view.View.SYSTEM_UI_FLAG_LAYOUT_STABLE)
      } else {
        android.view.View.SYSTEM_UI_FLAG_VISIBLE
      }
    }
  }

  private fun launchQrScanner() {
    val options = ScanOptions()
      .setDesiredBarcodeFormats(ScanOptions.QR_CODE)
      .setBeepEnabled(false)
      .setCaptureActivity(PortraitCaptureActivity::class.java)
      .setOrientationLocked(true)
    val intent = ScanContract().createIntent(activity, options)
    activity.startActivityForResult(intent, REQ_QR_SCAN)
  }

  fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
    when (requestCode) {
      REQ_BILIBILI_LOGIN -> {
        val pending = pendingBilibiliLoginResult ?: return false
        pendingBilibiliLoginResult = null
        if (resultCode == Activity.RESULT_OK) {
          val cookie = data?.getStringExtra(BilibiliLoginActivity.EXTRA_COOKIE)
          if (!cookie.isNullOrBlank()) {
            scope.launch {
              runCatching { repo.mergeBilibiliCookie(cookie) }
              withContext(Dispatchers.Main) { pending.success(cookie) }
            }
          } else {
            pending.success(null)
          }
        } else {
          pending.success(null)
        }
        return true
      }

      REQ_QR_SCAN -> {
        val pending = pendingQrScanResult ?: return false
        pendingQrScanResult = null
        val scanResult = ScanContract().parseResult(resultCode, data)
        val contents = scanResult.contents?.trim()?.takeIf { it.isNotBlank() }
        pending.success(contents)
        return true
      }
    }
    return false
  }

  fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray): Boolean {
    if (requestCode == REQ_CAMERA_PERMISSION) {
      val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
      if (granted) {
        launchQrScanner()
      } else {
        pendingQrScanResult?.success(null)
        pendingQrScanResult = null
      }
      return true
    }
    return false
  }

  // --- Danmaku EventChannel ---
  override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
    danmakuJob?.cancel()
    if (events == null) return
    val map = arguments as? Map<*, *> ?: return
    val platform = parsePlatform(map["platform"] as? String)
    val roomId = (map["roomId"] as? String).orEmpty().trim()
    if (roomId.isEmpty()) return

    danmakuJob = scope.launch {
      try {
        repo.observeDanmaku(platform, roomId).collect { event ->
          val payload = danmakuEventToMap(event)
          withContext(Dispatchers.Main) {
            runCatching { events.success(payload) }
          }
        }
      } catch (t: Throwable) {
        withContext(Dispatchers.Main) {
          runCatching { events.error("DANMAKU_ERROR", t.message ?: "弹幕连接异常", null) }
        }
      }
    }
  }

  override fun onCancel(arguments: Any?) {
    danmakuJob?.cancel()
    danmakuJob = null
  }
}
