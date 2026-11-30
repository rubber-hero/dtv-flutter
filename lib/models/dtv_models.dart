import 'package:flutter/material.dart';

enum AppThemeMode {
  system('System', '跟随系统'),
  light('Light', '浅色清透'),
  dark('Dark', '深色影院');

  const AppThemeMode(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static AppThemeMode fromWire(String? raw) {
    return AppThemeMode.values.firstWhere(
      (e) => e.wireValue.toLowerCase() == (raw ?? '').toLowerCase(),
      orElse: () => AppThemeMode.system,
    );
  }

  ThemeMode toFlutterThemeMode() => switch (this) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.light => ThemeMode.light,
        AppThemeMode.dark => ThemeMode.dark,
      };
}

enum AppSeedColor {
  green('green', '极光绿', Color(0xFF2E7D32)),
  blue('blue', '谷歌蓝', Color(0xFF1A73E8)),
  purple('purple', '暮光紫', Color(0xFF6750A4)),
  orange('orange', '暖阳橙', Color(0xFFD84315)),
  pink('pink', '樱花粉', Color(0xFFC2185B));

  const AppSeedColor(this.id, this.label, this.color);
  final String id;
  final String label;
  final Color color;

  static AppSeedColor fromId(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return AppSeedColor.values.firstWhere(
      (e) => e.id == normalized,
      orElse: () => AppSeedColor.green,
    );
  }
}

enum PlatformType {
  douyu('douyu', '斗鱼', Color(0xFFFF7A1A), 'assets/icons/douyu.webp'),
  huya('huya', '虎牙', Color(0xFFF5A623), 'assets/icons/huya.webp'),
  douyin('douyin', '抖音', Color(0xFF00C2D1), 'assets/icons/douyin.webp'),
  bilibili('bilibili', 'B站', Color(0xFFFB7299), 'assets/icons/bilibili.webp');

  const PlatformType(this.id, this.label, this.accent, this.assetPath);
  final String id;
  final String label;
  final Color accent;
  final String assetPath;

  static PlatformType fromId(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return PlatformType.values.firstWhere(
      (e) => e.id == normalized,
      orElse: () => PlatformType.douyu,
    );
  }

  static PlatformType? tryFromId(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final normalized = raw.trim().toLowerCase();
    for (final item in PlatformType.values) {
      if (item.id == normalized) return item;
    }
    return null;
  }
}

class Streamer {
  const Streamer({
    required this.platform,
    required this.roomId,
    required this.name,
    required this.title,
    required this.viewerText,
    this.avatarUrl,
    this.coverUrl,
    this.isLive = true,
  });

  final PlatformType platform;
  final String roomId;
  final String name;
  final String title;
  final String viewerText;
  final String? avatarUrl;
  final String? coverUrl;
  final bool isLive;

  String get key => '${platform.id}:$roomId';

  /// Native Kotlin `AppState.streamerKey` uses enum `.name` (`Douyu`, `Huya`, ...).
  String get nativeKey {
    final cap = switch (platform) {
      PlatformType.douyu => 'Douyu',
      PlatformType.huya => 'Huya',
      PlatformType.douyin => 'Douyin',
      PlatformType.bilibili => 'Bilibili',
    };
    return '$cap:$roomId';
  }

  Streamer copyWith({
    PlatformType? platform,
    String? roomId,
    String? name,
    String? title,
    String? viewerText,
    String? avatarUrl,
    String? coverUrl,
    bool? isLive,
  }) {
    return Streamer(
      platform: platform ?? this.platform,
      roomId: roomId ?? this.roomId,
      name: name ?? this.name,
      title: title ?? this.title,
      viewerText: viewerText ?? this.viewerText,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverUrl: coverUrl ?? this.coverUrl,
      isLive: isLive ?? this.isLive,
    );
  }

  factory Streamer.fromMap(Map<Object?, Object?> map) {
    return Streamer(
      platform: PlatformType.fromId(map['platform'] as String?),
      roomId: (map['roomId'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      title: (map['title'] as String? ?? '').trim(),
      viewerText: (map['viewerText'] as String? ?? '').trim(),
      avatarUrl: (map['avatarUrl'] as String?)?.trim().isEmpty == true
          ? null
          : map['avatarUrl'] as String?,
      coverUrl: (map['coverUrl'] as String?)?.trim().isEmpty == true
          ? null
          : map['coverUrl'] as String?,
      isLive: (map['isLive'] as bool?) ?? true,
    );
  }

  Map<String, Object?> toMap() => {
        'platform': platform.id,
        'roomId': roomId,
        'name': name,
        'title': title,
        'viewerText': viewerText,
        'avatarUrl': avatarUrl,
        'coverUrl': coverUrl,
        'isLive': isLive,
      };
}

class SubscribedPartition {
  const SubscribedPartition({
    required this.id,
    required this.name,
    this.platform,
  });

  final String id;
  final String name;
  final PlatformType? platform;

  String get key => '${platform?.id ?? "any"}:$id';

  factory SubscribedPartition.fromMap(Map<Object?, Object?> map) {
    return SubscribedPartition(
      id: (map['id'] as String? ?? '').trim(),
      name: (map['name'] as String? ?? '').trim(),
      platform: PlatformType.tryFromId(map['platform'] as String?),
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'platform': platform?.id,
      };
}

class PlaybackPreference {
  const PlaybackPreference({
    required this.platform,
    required this.roomId,
    this.qualityId,
    this.lineId,
  });

  final PlatformType platform;
  final String roomId;
  final String? qualityId;
  final String? lineId;

  String get key => '${platform.id}:${roomId.trim()}';

  factory PlaybackPreference.fromMap(Map<Object?, Object?> map) {
    return PlaybackPreference(
      platform: PlatformType.fromId(map['platform'] as String?),
      roomId: (map['roomId'] as String? ?? '').trim(),
      qualityId: map['qualityId'] as String?,
      lineId: map['lineId'] as String?,
    );
  }

  Map<String, Object?> toMap() => {
        'platform': platform.id,
        'roomId': roomId,
        'qualityId': qualityId,
        'lineId': lineId,
      };
}

class CategoryGroup {
  const CategoryGroup({
    required this.id,
    required this.name,
    required this.children,
  });

  final String id;
  final String name;
  final List<CategoryItem> children;
}

class CategoryItem {
  const CategoryItem({
    required this.platform,
    required this.partitionId,
    required this.name,
    this.primaryParam = '',
    this.secondaryParam = '',
    this.iconUrl,
  });

  final PlatformType platform;

  /// Canonical subscribed partition id matching original DTV format:
  /// - douyu: `douyu:c2:<cate2Id>`
  /// - huya: `huya:<gid>`
  /// - bilibili: `bilibili:<parentAreaId>:<areaId>`
  /// - douyin: `douyin:<partitionType>:<partition>`
  final String partitionId;
  final String name;
  final String primaryParam;
  final String secondaryParam;
  final String? iconUrl;

  SubscribedPartition toSubscribedPartition() => SubscribedPartition(
        id: partitionId,
        name: name,
        platform: platform,
      );
}

class DouyuCate3 {
  const DouyuCate3({required this.id, required this.name, this.iconUrl});
  final String id;
  final String name;
  final String? iconUrl;

  factory DouyuCate3.fromMap(Map<Object?, Object?> map) => DouyuCate3(
        id: (map['id'] as String? ?? '').trim(),
        name: (map['name'] as String? ?? '').trim(),
        iconUrl: map['iconUrl'] as String?,
      );
}

class PlaybackQuality {
  const PlaybackQuality({required this.id, required this.label});
  final String id;
  final String label;

  factory PlaybackQuality.fromMap(Map<Object?, Object?> map) => PlaybackQuality(
        id: (map['id'] as String? ?? '').trim(),
        label: (map['label'] as String? ?? '').trim(),
      );
}

class PlaybackLine {
  const PlaybackLine({
    required this.id,
    required this.label,
    required this.qualities,
  });

  final String id;
  final String label;
  final List<PlaybackQuality> qualities;

  factory PlaybackLine.fromMap(Map<Object?, Object?> map) {
    final rawQ = (map['qualities'] as List?) ?? const [];
    return PlaybackLine(
      id: (map['id'] as String? ?? '').trim(),
      label: (map['label'] as String? ?? '').trim(),
      qualities: rawQ
          .whereType<Map<Object?, Object?>>()
          .map(PlaybackQuality.fromMap)
          .toList(),
    );
  }
}

class PlaybackOptions {
  const PlaybackOptions({
    this.lines = const [],
    this.defaultLineId,
    this.defaultQualityId,
  });

  final List<PlaybackLine> lines;
  final String? defaultLineId;
  final String? defaultQualityId;

  factory PlaybackOptions.fromMap(Map<Object?, Object?> map) {
    final rawLines = (map['lines'] as List?) ?? const [];
    return PlaybackOptions(
      lines: rawLines
          .whereType<Map<Object?, Object?>>()
          .map(PlaybackLine.fromMap)
          .toList(),
      defaultLineId: map['defaultLineId'] as String?,
      defaultQualityId: map['defaultQualityId'] as String?,
    );
  }
}

class ResolvedPlayback {
  const ResolvedPlayback({
    required this.url,
    this.qualityId,
    this.lineId,
  });

  final String url;
  final String? qualityId;
  final String? lineId;

  factory ResolvedPlayback.fromMap(Map<Object?, Object?> map) =>
      ResolvedPlayback(
        url: (map['url'] as String? ?? '').trim(),
        qualityId: map['qualityId'] as String?,
        lineId: map['lineId'] as String?,
      );
}

class DanmakuMessage {
  const DanmakuMessage({
    required this.roomId,
    required this.user,
    required this.content,
    this.userLevel = 0,
    this.fansClubLevel = 0,
    this.colorHex,
    this.displayId = 0,
  });

  final String roomId;
  final String user;
  final String content;
  final int userLevel;
  final int fansClubLevel;
  final String? colorHex;
  final int displayId;

  Color? get parsedColor {
    final hex = colorHex?.replaceAll('#', '').trim();
    if (hex == null || hex.isEmpty) return null;
    if (hex.length == 6) {
      final val = int.tryParse('FF$hex', radix: 16);
      if (val != null) return Color(val);
    } else if (hex.length == 8) {
      final val = int.tryParse(hex, radix: 16);
      if (val != null) return Color(val);
    }
    return null;
  }

  factory DanmakuMessage.fromMap(Map<Object?, Object?> map) => DanmakuMessage(
        roomId: (map['roomId'] as String? ?? '').trim(),
        user: (map['user'] as String? ?? '').trim(),
        content: (map['content'] as String? ?? '').trim(),
        userLevel: (map['userLevel'] as num?)?.toInt() ?? 0,
        fansClubLevel: (map['fansClubLevel'] as num?)?.toInt() ?? 0,
        colorHex: map['color'] as String?,
        displayId: (map['displayId'] as num?)?.toInt() ?? 0,
      );
}

class DanmakuEvent {
  const DanmakuEvent({
    required this.phase,
    this.attempt = 0,
    this.failure,
    this.message,
  });

  final String phase;
  final int attempt;
  final String? failure;
  final DanmakuMessage? message;

  factory DanmakuEvent.fromMap(Map<Object?, Object?> map) {
    final msgRaw = map['message'];
    return DanmakuEvent(
      phase: (map['phase'] as String? ?? 'Connecting'),
      attempt: (map['attempt'] as num?)?.toInt() ?? 0,
      failure: map['failure'] as String?,
      message: msgRaw is Map<Object?, Object?>
          ? DanmakuMessage.fromMap(msgRaw)
          : null,
    );
  }
}

class LanSyncServerInfo {
  const LanSyncServerInfo({
    required this.port,
    required this.hosts,
    required this.token,
  });

  final int port;
  final List<String> hosts;
  final String token;

  String? get preferredShareUrl {
    final lanHost = hosts.firstWhere(
      (h) => h != '127.0.0.1' && h != 'localhost',
      orElse: () => hosts.isNotEmpty ? hosts.first : '',
    );
    if (lanHost.isEmpty) return null;
    return 'http://$lanHost:$port/dtv-sync?token=$token';
  }

  factory LanSyncServerInfo.fromMap(Map<Object?, Object?> map) =>
      LanSyncServerInfo(
        port: (map['port'] as num?)?.toInt() ?? 38999,
        hosts: ((map['hosts'] as List?) ?? const [])
            .whereType<String>()
            .toList(),
        token: (map['token'] as String? ?? 'dtv'),
      );
}

class LanSyncPeer {
  const LanSyncPeer({
    required this.name,
    required this.host,
    required this.port,
    required this.baseUrl,
    this.token,
  });

  final String name;
  final String host;
  final int port;
  final String baseUrl;
  final String? token;

  String get importTarget =>
      token != null && token!.isNotEmpty ? '$baseUrl/dtv-sync?token=$token' : baseUrl;

  factory LanSyncPeer.fromMap(Map<Object?, Object?> map) => LanSyncPeer(
        name: (map['name'] as String? ?? '').trim(),
        host: (map['host'] as String? ?? '').trim(),
        port: (map['port'] as num?)?.toInt() ?? 38999,
        baseUrl: (map['baseUrl'] as String? ?? '').trim(),
        token: map['token'] as String?,
      );
}

class LanSyncManifestPreview {
  const LanSyncManifestPreview({
    required this.baseUrl,
    required this.token,
    required this.exportedAt,
    required this.client,
    this.appVersion,
    required this.followedStreamers,
    required this.customCategories,
    required this.totalBytes,
  });

  final String baseUrl;
  final String token;
  final String exportedAt;
  final String client;
  final String? appVersion;
  final int followedStreamers;
  final int customCategories;
  final int totalBytes;

  factory LanSyncManifestPreview.fromMap(Map<Object?, Object?> map) =>
      LanSyncManifestPreview(
        baseUrl: (map['baseUrl'] as String? ?? ''),
        token: (map['token'] as String? ?? 'dtv'),
        exportedAt: (map['exportedAt'] as String? ?? ''),
        client: (map['client'] as String? ?? ''),
        appVersion: map['appVersion'] as String?,
        followedStreamers: (map['followedStreamers'] as num?)?.toInt() ?? 0,
        customCategories: (map['customCategories'] as num?)?.toInt() ?? 0,
        totalBytes: (map['totalBytes'] as num?)?.toInt() ?? 0,
      );
}

class LanSyncImportSummary {
  const LanSyncImportSummary({
    required this.addedFollowedStreamers,
    required this.addedSubscribedPartitions,
    required this.addedDanmuBlockKeywords,
    required this.skippedPartitions,
  });

  final int addedFollowedStreamers;
  final int addedSubscribedPartitions;
  final int addedDanmuBlockKeywords;
  final int skippedPartitions;

  factory LanSyncImportSummary.fromMap(Map<Object?, Object?> map) =>
      LanSyncImportSummary(
        addedFollowedStreamers:
            (map['addedFollowedStreamers'] as num?)?.toInt() ?? 0,
        addedSubscribedPartitions:
            (map['addedSubscribedPartitions'] as num?)?.toInt() ?? 0,
        addedDanmuBlockKeywords:
            (map['addedDanmuBlockKeywords'] as num?)?.toInt() ?? 0,
        skippedPartitions: (map['skippedPartitions'] as num?)?.toInt() ?? 0,
      );
}
