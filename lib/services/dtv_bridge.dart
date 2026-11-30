import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/dtv_models.dart';

class DtvBridge {
  DtvBridge._();
  static final DtvBridge instance = DtvBridge._();

  static const MethodChannel _core = MethodChannel('dtv.mobile/core');
  static const EventChannel _danmaku = EventChannel('dtv.mobile/danmaku');

  bool get isNativeAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<T?> _invoke<T>(String method, [Map<String, Object?>? args]) async {
    if (!isNativeAndroid) return null;
    try {
      return await _core.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null;
    }
  }

  // --- Persistence ---
  Future<Map<Object?, Object?>?> loadAllState() async {
    return _invoke<Map<Object?, Object?>>('loadAllState');
  }

  Future<void> saveThemeMode(AppThemeMode mode) async {
    await _invoke('saveThemeMode', {'themeMode': mode.wireValue});
  }

  Future<void> saveSeedColor(AppSeedColor seed) async {
    await _invoke('saveSeedColor', {'seedColorId': seed.id});
  }

  Future<void> saveFollowedStreamers(List<Streamer> items) async {
    await _invoke('saveFollowedStreamers', {
      'items': items.map((e) => e.toMap()).toList(),
    });
  }

  Future<void> savePinnedKeys(List<String> keys) async {
    await _invoke('savePinnedKeys', {'keys': keys});
  }

  Future<void> saveSubscribedPartitions(List<SubscribedPartition> items) async {
    await _invoke('saveSubscribedPartitions', {
      'items': items.map((e) => e.toMap()).toList(),
    });
  }

  Future<void> saveDanmuBlockKeywords(List<String> keywords) async {
    await _invoke('saveDanmuBlockKeywords', {'keywords': keywords});
  }

  Future<void> saveDanmakuSettings({
    double? landscapeFontScale,
    double? fontScale,
    double? opacity,
    double? areaFraction,
  }) async {
    await _invoke('saveDanmakuSettings', {
      if (landscapeFontScale != null) 'landscapeFontScale': landscapeFontScale,
      if (fontScale != null) 'fontScale': fontScale,
      if (opacity != null) 'opacity': opacity,
      if (areaFraction != null) 'areaFraction': areaFraction,
    });
  }

  Future<void> saveSimpleModeByPlatform(Map<PlatformType, bool> map) async {
    await _invoke('saveSimpleModeByPlatform', {
      'map': {for (final e in map.entries) e.key.id: e.value},
    });
  }

  Future<void> savePlaybackPreferences(List<PlaybackPreference> items) async {
    await _invoke('savePlaybackPreferences', {
      'items': items.map((e) => e.toMap()).toList(),
    });
  }

  // --- Categories ---
  Future<List<CategoryGroup>> fetchCategories(PlatformType platform) async {
    if (!isNativeAndroid) return _fallbackCategories(platform);

    switch (platform) {
      case PlatformType.douyu:
        final raw = await _invoke<List<Object?>>('fetchDouyuCategories') ?? [];
        return raw.whereType<Map<Object?, Object?>>().map((c1) {
          final c2List = ((c1['cate2List'] as List?) ?? const [])
              .whereType<Map<Object?, Object?>>()
              .map((c2) {
            final id = (c2['id'] as String? ?? '').trim();
            return CategoryItem(
              platform: PlatformType.douyu,
              partitionId: 'douyu:c2:$id',
              name: (c2['name'] as String? ?? '').trim(),
              primaryParam: id,
              secondaryParam: (c2['shortName'] as String? ?? '').trim(),
              iconUrl: c2['iconUrl'] as String?,
            );
          }).toList();
          return CategoryGroup(
            id: (c1['id'] as String? ?? ''),
            name: (c1['name'] as String? ?? ''),
            children: c2List,
          );
        }).where((g) => g.children.isNotEmpty).toList();

      case PlatformType.huya:
        final raw = await _invoke<List<Object?>>('fetchHuyaCategories') ?? [];
        return raw.whereType<Map<Object?, Object?>>().map((c1) {
          final c2List = ((c1['cate2List'] as List?) ?? const [])
              .whereType<Map<Object?, Object?>>()
              .map((c2) {
            final gid = (c2['gid'] as String? ?? '').trim();
            return CategoryItem(
              platform: PlatformType.huya,
              partitionId: 'huya:$gid',
              name: (c2['name'] as String? ?? '').trim(),
              primaryParam: gid,
            );
          }).toList();
          return CategoryGroup(
            id: (c1['name'] as String? ?? ''),
            name: (c1['name'] as String? ?? ''),
            children: c2List,
          );
        }).where((g) => g.children.isNotEmpty).toList();

      case PlatformType.bilibili:
        final raw =
            await _invoke<List<Object?>>('fetchBilibiliCategories') ?? [];
        return raw.whereType<Map<Object?, Object?>>().map((c1) {
          final parentId = (c1['parentAreaId'] as num?)?.toInt() ?? 0;
          final c2List = ((c1['cate2List'] as List?) ?? const [])
              .whereType<Map<Object?, Object?>>()
              .map((c2) {
            final areaId = (c2['areaId'] as num?)?.toInt() ?? 0;
            final pId = (c2['parentAreaId'] as num?)?.toInt() ?? parentId;
            return CategoryItem(
              platform: PlatformType.bilibili,
              partitionId: 'bilibili:$pId:$areaId',
              name: (c2['name'] as String? ?? '').trim(),
              primaryParam: pId.toString(),
              secondaryParam: areaId.toString(),
            );
          }).toList();
          return CategoryGroup(
            id: parentId.toString(),
            name: (c1['name'] as String? ?? ''),
            children: c2List,
          );
        }).where((g) => g.children.isNotEmpty).toList();

      case PlatformType.douyin:
        final raw = await _invoke<List<Object?>>('fetchDouyinCategories') ?? [];
        return raw.whereType<Map<Object?, Object?>>().map((c1) {
          final c2List = ((c1['cate2List'] as List?) ?? const [])
              .whereType<Map<Object?, Object?>>()
              .map((c2) {
            final partition = (c2['partition'] as String? ?? '').trim();
            final partitionType = (c2['partitionType'] as String? ?? '').trim();
            return CategoryItem(
              platform: PlatformType.douyin,
              partitionId: 'douyin:$partitionType:$partition',
              name: (c2['name'] as String? ?? '').trim(),
              primaryParam: partition,
              secondaryParam: partitionType,
            );
          }).toList();
          return CategoryGroup(
            id: (c1['name'] as String? ?? ''),
            name: (c1['name'] as String? ?? ''),
            children: c2List,
          );
        }).where((g) => g.children.isNotEmpty).toList();
    }
  }

  Future<List<DouyuCate3>> fetchDouyuThreeCate(String cate2Id) async {
    final raw = await _invoke<List<Object?>>('fetchDouyuThreeCate', {
          'cate2Id': cate2Id,
        }) ??
        [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(DouyuCate3.fromMap)
        .toList();
  }

  // --- Live Lists ---
  Future<List<Streamer>> fetchLiveList({
    required CategoryItem category,
    required int page,
    int limit = 20,
    String? douyuCate3Id,
  }) async {
    if (!isNativeAndroid) return _fallbackLiveList(category.platform);

    Map<Object?, Object?>? res;
    switch (category.platform) {
      case PlatformType.douyu:
        if (douyuCate3Id != null && douyuCate3Id.isNotEmpty) {
          res = await _invoke<Map<Object?, Object?>>(
            'fetchDouyuLiveListByCate3',
            {'cate3Id': douyuCate3Id, 'page': page, 'limit': limit},
          );
        } else {
          res = await _invoke<Map<Object?, Object?>>(
            'fetchDouyuLiveListByCate2',
            {
              'cate2Id': category.primaryParam,
              'offset': (page - 1) * limit,
              'limit': limit,
            },
          );
        }
      case PlatformType.huya:
        res = await _invoke<Map<Object?, Object?>>('fetchHuyaLiveList', {
          'gid': category.primaryParam,
          'page': page,
          'limit': limit,
        });
      case PlatformType.bilibili:
        res = await _invoke<Map<Object?, Object?>>('fetchBilibiliLiveList', {
          'parentAreaId': int.tryParse(category.primaryParam) ?? 0,
          'areaId': int.tryParse(category.secondaryParam) ?? 0,
          'page': page,
          'pageSize': limit,
        });
      case PlatformType.douyin:
        res = await _invoke<Map<Object?, Object?>>(
          'fetchDouyinPartitionLiveList',
          {
            'partition': category.primaryParam,
            'partitionType': category.secondaryParam,
            'offset': (page - 1) * limit,
            'limit': limit,
            'msToken': '',
          },
        );
    }

    final rawItems = (res?['items'] as List?) ?? const [];
    return rawItems
        .whereType<Map<Object?, Object?>>()
        .map(Streamer.fromMap)
        .toList();
  }

  Future<List<Streamer>> searchAnchors(
    PlatformType platform,
    String keyword,
  ) async {
    if (!isNativeAndroid) {
      return _fallbackLiveList(platform)
          .where((s) =>
              s.name.contains(keyword) || s.title.contains(keyword))
          .toList();
    }
    final raw = await _invoke<List<Object?>>('searchAnchors', {
          'platform': platform.id,
          'keyword': keyword,
        }) ??
        [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(Streamer.fromMap)
        .toList();
  }

  Future<Streamer?> fetchFollowedStreamerSnapshot(Streamer streamer) async {
    final raw = await _invoke<Map<Object?, Object?>>(
      'fetchFollowedStreamerSnapshot',
      {'streamer': streamer.toMap()},
    );
    if (raw == null) return null;
    return Streamer.fromMap(raw);
  }

  // --- Playback ---
  Future<PlaybackOptions> fetchPlaybackOptions(
    PlatformType platform,
    String roomId,
  ) async {
    final raw = await _invoke<Map<Object?, Object?>>('fetchPlaybackOptions', {
      'platform': platform.id,
      'roomId': roomId,
    });
    if (raw == null) return const PlaybackOptions();
    return PlaybackOptions.fromMap(raw);
  }

  Future<ResolvedPlayback> resolvePlayback({
    required PlatformType platform,
    required String roomId,
    String? qualityId,
    String? lineId,
  }) async {
    final raw = await _invoke<Map<Object?, Object?>>('resolvePlayback', {
      'platform': platform.id,
      'roomId': roomId,
      if (qualityId != null) 'qualityId': qualityId,
      if (lineId != null) 'lineId': lineId,
    });
    if (raw == null) {
      throw StateError('无法解析播放地址（当前不在 Android 原生环境）');
    }
    return ResolvedPlayback.fromMap(raw);
  }

  // --- Danmaku Stream ---
  Stream<DanmakuEvent> observeDanmaku(PlatformType platform, String roomId) {
    if (!isNativeAndroid) return const Stream.empty();
    return _danmaku
        .receiveBroadcastStream({'platform': platform.id, 'roomId': roomId})
        .where((event) => event is Map<Object?, Object?>)
        .map((event) => DanmakuEvent.fromMap(event as Map<Object?, Object?>));
  }

  // --- Bilibili Auth ---
  Future<String?> getBilibiliCookie() => _invoke<String>('getBilibiliCookie');

  Future<String?> openBilibiliWebLogin() =>
      _invoke<String>('openBilibiliWebLogin');

  Future<void> clearBilibiliCookie() async {
    await _invoke('clearBilibiliCookie');
  }

  // --- LAN Sync ---
  Future<LanSyncServerInfo?> startLanSyncServer() async {
    final raw = await _invoke<Map<Object?, Object?>>('startLanSyncServer');
    return raw == null ? null : LanSyncServerInfo.fromMap(raw);
  }

  Future<void> stopLanSyncServer() async {
    await _invoke('stopLanSyncServer');
  }

  Future<LanSyncServerInfo?> getLanSyncServerStatus() async {
    final raw = await _invoke<Map<Object?, Object?>>('getLanSyncServerStatus');
    return raw == null ? null : LanSyncServerInfo.fromMap(raw);
  }

  Future<List<LanSyncPeer>> discoverLanSyncPeers({int timeoutMs = 1800}) async {
    final raw = await _invoke<List<Object?>>('discoverLanSyncPeers', {
          'timeoutMs': timeoutMs,
        }) ??
        [];
    return raw
        .whereType<Map<Object?, Object?>>()
        .map(LanSyncPeer.fromMap)
        .toList();
  }

  Future<LanSyncManifestPreview?> fetchLanSyncManifest(String input) async {
    final raw = await _invoke<Map<Object?, Object?>>(
      'fetchLanSyncManifest',
      {'input': input},
    );
    return raw == null ? null : LanSyncManifestPreview.fromMap(raw);
  }

  Future<LanSyncImportSummary?> importLanSyncFromUrl(String input) async {
    final raw = await _invoke<Map<Object?, Object?>>(
      'importLanSyncFromUrl',
      {'input': input},
    );
    return raw == null ? null : LanSyncImportSummary.fromMap(raw);
  }

  Future<String?> scanQrCode() => _invoke<String>('scanQrCode');

  // --- System Controls ---
  Future<void> setFullscreen(bool enabled) async {
    await _invoke('setFullscreen', {'enabled': enabled});
  }

  Future<double> getWindowBrightness() async {
    return (await _invoke<double>('getWindowBrightness')) ?? 0.5;
  }

  Future<void> setWindowBrightness(double value) async {
    await _invoke('setWindowBrightness', {'value': value.clamp(0.02, 1.0)});
  }

  Future<double> getVolume() async {
    return (await _invoke<double>('getVolume')) ?? 0.5;
  }

  Future<double> setVolume(double value) async {
    return (await _invoke<double>('setVolume', {'value': value.clamp(0.0, 1.0)})) ??
        value;
  }

  // --- Preview fallbacks for non-Android hosts (tests / desktop UI checks) ---
  List<CategoryGroup> _fallbackCategories(PlatformType platform) => [
        CategoryGroup(
          id: 'hot',
          name: '热门游戏',
          children: [
            CategoryItem(
              platform: platform,
              partitionId: '${platform.id}:lol',
              name: '英雄联盟',
              primaryParam: '1',
            ),
            CategoryItem(
              platform: platform,
              partitionId: '${platform.id}:wzry',
              name: '王者荣耀',
              primaryParam: '2',
            ),
            CategoryItem(
              platform: platform,
              partitionId: '${platform.id}:cs2',
              name: 'CS2',
              primaryParam: '3',
            ),
          ],
        ),
      ];

  List<Streamer> _fallbackLiveList(PlatformType platform) => [
        Streamer(
          platform: platform,
          roomId: '10001',
          name: '${platform.label}精选主播',
          title: '请在 Android 真机运行以加载真实直播流与弹幕',
          viewerText: '12.4万',
          isLive: true,
        ),
      ];
}
