import 'package:flutter/foundation.dart';
import '../models/dtv_models.dart';
import '../services/dtv_bridge.dart';

class DtvController extends ChangeNotifier {
  DtvController({DtvBridge? bridge}) : _bridge = bridge ?? DtvBridge.instance;

  final DtvBridge _bridge;
  DtvBridge get bridge => _bridge;

  bool initialized = false;
  bool refreshingFollowed = false;
  bool bilibiliLoggedIn = false;

  AppThemeMode themeMode = AppThemeMode.system;
  AppSeedColor seedColor = AppSeedColor.green;
  List<Streamer> followedStreamers = [];
  List<String> pinnedKeys = [];
  List<SubscribedPartition> subscribedPartitions = [];
  List<String> danmuBlockKeywords = [];
  Map<PlatformType, bool> simpleModeByPlatform = {};
  Map<String, PlaybackPreference> playbackPreferences = {};

  double danmakuFontScale = 1.0;
  double landscapeDanmakuFontScale = 1.2;
  double danmakuOpacity = 1.0;
  double danmakuAreaFraction = 0.5;

  final Map<PlatformType, List<CategoryGroup>> _categoryCache = {};
  final List<String> recentSearches = [];

  Future<void> init() async {
    await reloadStateFromNative();
    initialized = true;
    notifyListeners();
    refreshBilibiliAuthStatus();
    if (followedStreamers.isNotEmpty) {
      refreshFollowedStreamers();
    }
  }

  Future<void> reloadStateFromNative() async {
    final map = await _bridge.loadAllState();
    if (map == null) return;

    themeMode = AppThemeMode.fromWire(map['themeMode'] as String?);
    seedColor = AppSeedColor.fromId(map['seedColorId'] as String?);
    followedStreamers = ((map['followedStreamers'] as List?) ?? const [])
        .whereType<Map<Object?, Object?>>()
        .map(Streamer.fromMap)
        .toList();
    pinnedKeys = ((map['pinnedKeys'] as List?) ?? const [])
        .whereType<String>()
        .toList();
    subscribedPartitions =
        ((map['subscribedPartitions'] as List?) ?? const [])
            .whereType<Map<Object?, Object?>>()
            .map(SubscribedPartition.fromMap)
            .toList();
    danmuBlockKeywords = ((map['danmuBlockKeywords'] as List?) ?? const [])
        .whereType<String>()
        .toList();
    landscapeDanmakuFontScale =
        ((map['landscapeDanmakuFontScale'] as num?)?.toDouble() ?? 1.2)
            .clamp(0.85, 2.0);
    danmakuFontScale =
        ((map['danmakuFontScale'] as num?)?.toDouble() ?? 1.0).clamp(0.85, 1.3);
    danmakuOpacity =
        ((map['danmakuOpacity'] as num?)?.toDouble() ?? 1.0).clamp(0.35, 1.0);
    danmakuAreaFraction =
        ((map['danmakuAreaFraction'] as num?)?.toDouble() ?? 0.5)
            .clamp(0.25, 1.0);

    final rawSimple = map['simpleModeByPlatform'];
    simpleModeByPlatform = {};
    if (rawSimple is Map<Object?, Object?>) {
      for (final entry in rawSimple.entries) {
        final p = PlatformType.tryFromId(entry.key as String?);
        if (p != null && entry.value is bool) {
          simpleModeByPlatform[p] = entry.value as bool;
        }
      }
    }

    final rawPrefs = (map['playbackPreferences'] as List?) ?? const [];
    playbackPreferences = {};
    for (final item in rawPrefs.whereType<Map<Object?, Object?>>()) {
      final pref = PlaybackPreference.fromMap(item);
      if (pref.roomId.isNotEmpty) {
        playbackPreferences[pref.key] = pref;
      }
    }
    notifyListeners();
  }

  Future<void> refreshBilibiliAuthStatus() async {
    final cookie = await _bridge.getBilibiliCookie();
    final next = cookie != null && cookie.trim().isNotEmpty;
    if (next != bilibiliLoggedIn) {
      bilibiliLoggedIn = next;
      notifyListeners();
    }
  }

  Future<bool> loginBilibili() async {
    final cookie = await _bridge.openBilibiliWebLogin();
    await refreshBilibiliAuthStatus();
    return cookie != null && cookie.trim().isNotEmpty;
  }

  Future<void> logoutBilibili() async {
    await _bridge.clearBilibiliCookie();
    bilibiliLoggedIn = false;
    notifyListeners();
  }

  // --- Theme ---
  Future<void> setThemeMode(AppThemeMode mode) async {
    if (themeMode == mode) return;
    themeMode = mode;
    notifyListeners();
    await _bridge.saveThemeMode(mode);
  }

  Future<void> setSeedColor(AppSeedColor color) async {
    if (seedColor == color) return;
    seedColor = color;
    notifyListeners();
    await _bridge.saveSeedColor(color);
  }

  Future<void> cycleDayNight(Brightness currentBrightness) async {
    final next = currentBrightness == Brightness.dark
        ? AppThemeMode.light
        : AppThemeMode.dark;
    await setThemeMode(next);
  }

  // --- Followed Streamers ---
  bool isFollowed(Streamer streamer) =>
      followedStreamers.any((s) => s.key == streamer.key);

  bool isPinned(Streamer streamer) =>
      pinnedKeys.contains(streamer.nativeKey) ||
      pinnedKeys.contains(streamer.key);

  List<Streamer> get orderedFollowedStreamers {
    final pinned = <Streamer>[];
    final live = <Streamer>[];
    final offline = <Streamer>[];
    for (final s in followedStreamers) {
      if (isPinned(s)) {
        pinned.add(s);
      } else if (s.isLive) {
        live.add(s);
      } else {
        offline.add(s);
      }
    }
    // Keep pinned live streamers before pinned offline streamers.
    pinned.sort((a, b) {
      if (a.isLive == b.isLive) return 0;
      return a.isLive ? -1 : 1;
    });
    return [...pinned, ...live, ...offline];
  }

  int get onlineFollowedCount =>
      followedStreamers.where((s) => s.isLive).length;

  Future<void> toggleFollow(Streamer streamer) async {
    final idx = followedStreamers.indexWhere((s) => s.key == streamer.key);
    if (idx >= 0) {
      followedStreamers.removeAt(idx);
      final removedPin = pinnedKeys.remove(streamer.nativeKey) |
          pinnedKeys.remove(streamer.key);
      if (removedPin) {
        await _bridge.savePinnedKeys(pinnedKeys);
      }
    } else {
      followedStreamers.insert(0, streamer);
    }
    notifyListeners();
    await _bridge.saveFollowedStreamers(followedStreamers);
  }

  Future<void> togglePin(Streamer streamer) async {
    if (isPinned(streamer)) {
      pinnedKeys.remove(streamer.nativeKey);
      pinnedKeys.remove(streamer.key);
    } else {
      pinnedKeys.insert(0, streamer.nativeKey);
    }
    notifyListeners();
    await _bridge.savePinnedKeys(pinnedKeys);
  }

  Future<void> moveFollowed(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex ||
        oldIndex < 0 ||
        oldIndex >= followedStreamers.length ||
        newIndex < 0 ||
        newIndex >= followedStreamers.length) {
      return;
    }
    final item = followedStreamers.removeAt(oldIndex);
    followedStreamers.insert(newIndex, item);
    notifyListeners();
    await _bridge.saveFollowedStreamers(followedStreamers);
  }

  Future<void> refreshFollowedStreamers() async {
    if (refreshingFollowed || followedStreamers.isEmpty) return;
    refreshingFollowed = true;
    notifyListeners();
    try {
      final snapshot = List<Streamer>.from(followedStreamers);
      var changed = false;
      final futures = snapshot.map((orig) async {
        final updated = await _bridge.fetchFollowedStreamerSnapshot(orig);
        if (updated == null) return;
        final idx = followedStreamers.indexWhere((s) => s.key == orig.key);
        if (idx >= 0) {
          followedStreamers[idx] = updated.copyWith(
            platform: orig.platform,
            roomId: orig.roomId,
          );
          changed = true;
        }
      });
      await Future.wait(futures);
      if (changed) {
        await _bridge.saveFollowedStreamers(followedStreamers);
      }
    } finally {
      refreshingFollowed = false;
      notifyListeners();
    }
  }

  // --- Categories & Subscribed Partitions ---
  Future<List<CategoryGroup>> getCategories(
    PlatformType platform, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _categoryCache.containsKey(platform)) {
      return _categoryCache[platform]!;
    }
    final groups = await _bridge.fetchCategories(platform);
    _categoryCache[platform] = groups;
    return groups;
  }

  List<SubscribedPartition> subscribedForPlatform(PlatformType platform) =>
      subscribedPartitions.where((p) => p.platform == platform).toList();

  bool isPartitionSubscribed(CategoryItem item) => subscribedPartitions.any(
        (p) => p.id == item.partitionId && p.platform == item.platform,
      );

  Future<void> togglePartitionSubscription(CategoryItem item) async {
    final idx = subscribedPartitions.indexWhere(
      (p) => p.id == item.partitionId && p.platform == item.platform,
    );
    if (idx >= 0) {
      subscribedPartitions.removeAt(idx);
    } else {
      subscribedPartitions.add(item.toSubscribedPartition());
    }
    notifyListeners();
    await _bridge.saveSubscribedPartitions(subscribedPartitions);
  }

  bool isSimpleMode(PlatformType platform) =>
      (simpleModeByPlatform[platform] ?? false) &&
      subscribedForPlatform(platform).isNotEmpty;

  Future<void> toggleSimpleMode(PlatformType platform) async {
    if (subscribedForPlatform(platform).isEmpty) return;
    simpleModeByPlatform[platform] = !(simpleModeByPlatform[platform] ?? false);
    notifyListeners();
    await _bridge.saveSimpleModeByPlatform(simpleModeByPlatform);
  }

  // --- Danmaku & Block Keywords ---
  bool isDanmakuBlocked(DanmakuMessage message) {
    if (danmuBlockKeywords.isEmpty) return false;
    final lowerContent = message.content.toLowerCase();
    final lowerUser = message.user.toLowerCase();
    for (final kw in danmuBlockKeywords) {
      final needle = kw.trim().toLowerCase();
      if (needle.isEmpty) continue;
      if (lowerContent.contains(needle) || lowerUser.contains(needle)) {
        return true;
      }
    }
    return false;
  }

  Future<void> addBlockKeyword(String keyword) async {
    final cleaned = keyword.trim();
    if (cleaned.isEmpty) return;
    if (danmuBlockKeywords
        .any((k) => k.toLowerCase() == cleaned.toLowerCase())) {
      return;
    }
    danmuBlockKeywords = [...danmuBlockKeywords, cleaned].take(40).toList();
    notifyListeners();
    await _bridge.saveDanmuBlockKeywords(danmuBlockKeywords);
  }

  Future<void> removeBlockKeyword(String keyword) async {
    danmuBlockKeywords.remove(keyword);
    notifyListeners();
    await _bridge.saveDanmuBlockKeywords(danmuBlockKeywords);
  }

  Future<void> updateDanmakuSettings({
    double? fontScale,
    double? landscapeFontScale,
    double? opacity,
    double? areaFraction,
  }) async {
    if (fontScale != null) danmakuFontScale = fontScale.clamp(0.85, 1.3);
    if (landscapeFontScale != null) {
      landscapeDanmakuFontScale = landscapeFontScale.clamp(0.85, 2.0);
    }
    if (opacity != null) danmakuOpacity = opacity.clamp(0.35, 1.0);
    if (areaFraction != null) {
      danmakuAreaFraction = areaFraction.clamp(0.25, 1.0);
    }
    notifyListeners();
    await _bridge.saveDanmakuSettings(
      fontScale: danmakuFontScale,
      landscapeFontScale: landscapeDanmakuFontScale,
      opacity: danmakuOpacity,
      areaFraction: danmakuAreaFraction,
    );
  }

  // --- Playback Preferences ---
  PlaybackPreference? preferenceFor(PlatformType platform, String roomId) =>
      playbackPreferences['${platform.id}:${roomId.trim()}'];

  Future<void> savePlaybackPreference({
    required PlatformType platform,
    required String roomId,
    String? qualityId,
    String? lineId,
  }) async {
    final pref = PlaybackPreference(
      platform: platform,
      roomId: roomId.trim(),
      qualityId: qualityId,
      lineId: lineId,
    );
    playbackPreferences[pref.key] = pref;
    await _bridge.savePlaybackPreferences(playbackPreferences.values.toList());
  }

  void addRecentSearch(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    recentSearches.remove(trimmed);
    recentSearches.insert(0, trimmed);
    if (recentSearches.length > 10) {
      recentSearches.removeLast();
    }
    notifyListeners();
  }
}
