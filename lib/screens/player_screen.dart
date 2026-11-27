import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';
import '../theme/dtv_theme.dart';
import '../widgets/native_exo_player.dart';
import '../widgets/scrolling_danmaku_overlay.dart';
import '../widgets/streamer_card.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.controller,
    required this.streamer,
  });

  final DtvController controller;
  final Streamer streamer;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  final NativeExoPlayerController _playerController =
      NativeExoPlayerController();
  final ScrollingDanmakuController _scrollingDanmaku =
      ScrollingDanmakuController();
  final ScrollController _chatScrollController = ScrollController();

  PlaybackOptions _options = const PlaybackOptions();
  String? _selectedLineId;
  String? _selectedQualityId;
  String? _resolvedUrl;

  bool _resolving = true;
  bool _buffering = true;
  bool _muted = false;
  bool _zoomToFill = false;
  bool _fullscreen = false;
  bool _danmakuEnabled = true;
  bool _controlsVisible = true;
  String? _error;

  Timer? _hideControlsTimer;

  // Danmaku stream state
  StreamSubscription<DanmakuEvent>? _danmakuSub;
  final List<DanmakuMessage> _messages = [];
  String _danmakuPhase = 'Connecting';
  bool _autoScrollChat = true;

  // Brightness / Volume gesture HUD
  String? _gestureLabel;
  IconData? _gestureIcon;
  double? _gestureValue;
  double _gestureStartValue = 0.5;
  bool _adjustingBrightness = false;

  @override
  void initState() {
    super.initState();
    _playerController.onBufferingChanged = (b) {
      if (mounted) setState(() => _buffering = b);
    };
    _playerController.onFirstFrame = () {
      if (mounted) setState(() => _buffering = false);
    };
    _playerController.onError = (msg) {
      if (mounted) {
        setState(() {
          _buffering = false;
          _error = msg;
        });
      }
    };

    _chatScrollController.addListener(() {
      if (!_chatScrollController.hasClients) return;
      final max = _chatScrollController.position.maxScrollExtent;
      final cur = _chatScrollController.position.pixels;
      final nearBottom = (max - cur) < 64;
      if (nearBottom != _autoScrollChat) {
        setState(() => _autoScrollChat = nearBottom);
      }
    });

    _bootstrapPlayback();
    _connectDanmaku();
    _scheduleHideControls();
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    _danmakuSub?.cancel();
    _playerController.dispose();
    _chatScrollController.dispose();
    _restoreSystemUi();
    super.dispose();
  }

  Future<void> _restoreSystemUi() async {
    await widget.controller.bridge.setFullscreen(false);
    await SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
    ]);
  }

  Future<void> _setFullscreen(bool enabled) async {
    if (_fullscreen == enabled) return;
    setState(() {
      _fullscreen = enabled;
      _controlsVisible = true;
    });
    await widget.controller.bridge.setFullscreen(enabled);
    if (enabled) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    _scheduleHideControls();
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(milliseconds: 3600), () {
      if (mounted && _controlsVisible && _error == null && !_resolving) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) {
      _scheduleHideControls();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  Future<void> _bootstrapPlayback() async {
    setState(() {
      _resolving = true;
      _error = null;
    });
    try {
      final pref = widget.controller.preferenceFor(
        widget.streamer.platform,
        widget.streamer.roomId,
      );
      final options = await widget.controller.bridge.fetchPlaybackOptions(
        widget.streamer.platform,
        widget.streamer.roomId,
      );
      if (!mounted) return;
      _options = options;

      String? lineId = pref?.lineId;
      if (lineId != null && !options.lines.any((l) => l.id == lineId)) {
        lineId = null;
      }
      lineId ??= options.defaultLineId ??
          (options.lines.isNotEmpty ? options.lines.first.id : null);

      PlaybackLine? selectedLine;
      for (final l in options.lines) {
        if (l.id == lineId) {
          selectedLine = l;
          break;
        }
      }
      String? qualityId = pref?.qualityId;
      if (qualityId != null &&
          selectedLine != null &&
          !selectedLine.qualities.any((q) => q.id == qualityId)) {
        qualityId = null;
      }
      qualityId ??= options.defaultQualityId ??
          (selectedLine != null && selectedLine.qualities.isNotEmpty
              ? selectedLine.qualities.first.id
              : null);

      await _resolveAndPlay(lineId: lineId, qualityId: qualityId);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resolving = false;
        _buffering = false;
        _error = '$e';
      });
    }
  }

  Future<void> _resolveAndPlay({String? lineId, String? qualityId}) async {
    setState(() {
      _resolving = true;
      _buffering = true;
      _error = null;
    });
    try {
      final resolved = await widget.controller.bridge.resolvePlayback(
        platform: widget.streamer.platform,
        roomId: widget.streamer.roomId,
        lineId: lineId,
        qualityId: qualityId,
      );
      if (!mounted) return;
      final nextLine = resolved.lineId ?? lineId;
      final nextQuality = resolved.qualityId ?? qualityId;
      setState(() {
        _selectedLineId = nextLine;
        _selectedQualityId = nextQuality;
        _resolvedUrl = resolved.url;
        _resolving = false;
      });
      await _playerController.setUrl(resolved.url);
      await widget.controller.savePlaybackPreference(
        platform: widget.streamer.platform,
        roomId: widget.streamer.roomId,
        lineId: nextLine,
        qualityId: nextQuality,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _resolving = false;
        _buffering = false;
        _error = '$e';
      });
    }
  }

  void _connectDanmaku() {
    _danmakuSub?.cancel();
    _danmakuSub = widget.controller.bridge
        .observeDanmaku(widget.streamer.platform, widget.streamer.roomId)
        .listen(
      (event) {
        if (!mounted) return;
        if (event.phase != _danmakuPhase) {
          setState(() => _danmakuPhase = event.phase);
        }
        final msg = event.message;
        if (msg == null || msg.content.isEmpty) return;
        if (widget.controller.isDanmakuBlocked(msg)) return;

        setState(() {
          _messages.add(msg);
          if (_messages.length > 260) {
            _messages.removeRange(0, _messages.length - 220);
          }
        });
        if (_fullscreen && _danmakuEnabled) {
          _scrollingDanmaku.emit(msg);
        }
        if (_autoScrollChat && _chatScrollController.hasClients) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_chatScrollController.hasClients && _autoScrollChat) {
              _chatScrollController.jumpTo(
                _chatScrollController.position.maxScrollExtent,
              );
            }
          });
        }
      },
      onError: (_) {
        if (mounted) setState(() => _danmakuPhase = 'Degraded');
      },
    );
  }

  String get _currentQualityLabel {
    for (final line in _options.lines) {
      if (line.id == _selectedLineId) {
        for (final q in line.qualities) {
          if (q.id == _selectedQualityId) return q.label;
        }
        return line.label;
      }
    }
    return '画质';
  }

  // --- Brightness & Volume Drag Gestures ---
  Future<void> _onVerticalDragStart(
    DragStartDetails details,
    double width,
  ) async {
    _adjustingBrightness = details.localPosition.dx < width * 0.5;
    if (_adjustingBrightness) {
      _gestureStartValue =
          await widget.controller.bridge.getWindowBrightness();
    } else {
      _gestureStartValue = await widget.controller.bridge.getVolume();
    }
    if (!mounted) return;
    setState(() {
      _gestureLabel = _adjustingBrightness ? '亮度' : '音量';
      _gestureIcon = _adjustingBrightness
          ? Icons.brightness_6_rounded
          : Icons.volume_up_rounded;
      _gestureValue = _gestureStartValue;
    });
  }

  Future<void> _onVerticalDragUpdate(
    DragUpdateDetails details,
    double height,
  ) async {
    if (_gestureValue == null) return;
    final delta = -(details.delta.dy / (height * 0.72));
    final next = (_gestureValue! + delta).clamp(0.0, 1.0);
    setState(() => _gestureValue = next);
    if (_adjustingBrightness) {
      await widget.controller.bridge.setWindowBrightness(next.clamp(0.02, 1.0));
    } else {
      await widget.controller.bridge.setVolume(next);
    }
  }

  void _onVerticalDragEnd(DragEndDetails _) {
    setState(() {
      _gestureLabel = null;
      _gestureIcon = null;
      _gestureValue = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fullscreen) {
          _setFullscreen(false);
        }
      },
      child: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          if (_fullscreen) {
            return Scaffold(
              backgroundColor: Colors.black,
              body: _buildVideoStage(isFullscreen: true),
            );
          }

          return Scaffold(
            body: Column(
              children: [
                // Top cinema player container
                Container(
                  color: Colors.black,
                  child: SafeArea(
                    bottom: false,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: _buildVideoStage(isFullscreen: false),
                    ),
                  ),
                ),

                // Streamer info & quick control bar
                _buildPortraitHeader(context),
                const Divider(height: 1),

                // Live danmaku chat stream
                Expanded(child: _buildPortraitDanmakuList(context)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildVideoStage({required bool isFullscreen}) {
    final ctrl = widget.controller;
    final followed = ctrl.isFollowed(widget.streamer);

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          onDoubleTap: () => _setFullscreen(!_fullscreen),
          onVerticalDragStart: (d) =>
              _onVerticalDragStart(d, constraints.maxWidth),
          onVerticalDragUpdate: (d) =>
              _onVerticalDragUpdate(d, constraints.maxHeight),
          onVerticalDragEnd: _onVerticalDragEnd,
          child: Stack(
            fit: StackFit.expand,
            children: [
              NativeExoPlayer(
                controller: _playerController,
                initialUrl: _resolvedUrl ?? '',
                zoomToFill: _zoomToFill,
                muted: _muted,
              ),

              // Scrolling danmaku overlay (fullscreen / landscape)
              if (isFullscreen)
                ScrollingDanmakuOverlay(
                  controller: _scrollingDanmaku,
                  enabled: _danmakuEnabled,
                  fontSize: 16 * ctrl.landscapeDanmakuFontScale,
                  opacity: ctrl.danmakuOpacity,
                  areaFraction: ctrl.danmakuAreaFraction,
                ),

              // Loading / Buffering indicator
              if ((_resolving || _buffering) && _error == null)
                Center(
                  child: GlassSurface(
                    blur: 14,
                    borderRadius: BorderRadius.circular(18),
                    color: Colors.black.withAlpha(130),
                    borderColor: Colors.white.withAlpha(32),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _resolving ? '正在解析直播流…' : '缓冲中…',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Error overlay
              if (_error != null)
                Container(
                  color: Colors.black.withAlpha(185),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white70,
                        size: 34,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _resolveAndPlay(
                          lineId: _selectedLineId,
                          qualityId: _selectedQualityId,
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('重试连接'),
                      ),
                    ],
                  ),
                ),

              // Brightness / Volume HUD
              if (_gestureValue != null && _gestureLabel != null)
                Center(
                  child: GlassSurface(
                    blur: 16,
                    borderRadius: BorderRadius.circular(20),
                    color: Colors.black.withAlpha(155),
                    borderColor: Colors.white.withAlpha(38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: SizedBox(
                      width: 150,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_gestureIcon, color: Colors.white, size: 24),
                          const SizedBox(height: 6),
                          Text(
                            '$_gestureLabel ${(_gestureValue! * 100).round()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: LinearProgressIndicator(
                              value: _gestureValue,
                              minHeight: 4,
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation(
                                Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Apple TV style translucent HUD controls
              IgnorePointer(
                ignoring: !_controlsVisible,
                child: AnimatedOpacity(
                  opacity: _controlsVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 220),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.28, 0.72, 1.0],
                        colors: [
                          Colors.black.withAlpha(175),
                          Colors.transparent,
                          Colors.transparent,
                          Colors.black.withAlpha(185),
                        ],
                      ),
                    ),
                    child: SafeArea(
                      top: isFullscreen,
                      bottom: isFullscreen,
                      left: isFullscreen,
                      right: isFullscreen,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            // Top HUD row
                            Row(
                              children: [
                                _HudIconButton(
                                  icon: Icons.arrow_back_ios_new_rounded,
                                  onTap: () {
                                    if (_fullscreen) {
                                      _setFullscreen(false);
                                    } else {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.streamer.title.isNotEmpty
                                            ? widget.streamer.title
                                            : widget.streamer.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      if (isFullscreen)
                                        Text(
                                          '${widget.streamer.name} · ${widget.streamer.platform.label}',
                                          style: TextStyle(
                                            color: Colors.white.withAlpha(190),
                                            fontSize: 11.5,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (isFullscreen)
                                  _HudIconButton(
                                    icon: followed
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: followed
                                        ? DtvColors.liveRed
                                        : Colors.white,
                                    onTap: () =>
                                        ctrl.toggleFollow(widget.streamer),
                                  ),
                                _HudIconButton(
                                  icon: Icons.refresh_rounded,
                                  onTap: () {
                                    _scheduleHideControls();
                                    _resolveAndPlay(
                                      lineId: _selectedLineId,
                                      qualityId: _selectedQualityId,
                                    );
                                  },
                                ),
                              ],
                            ),

                            // Bottom HUD row
                            Row(
                              children: [
                                _HudIconButton(
                                  icon: _muted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  onTap: () {
                                    setState(() => _muted = !_muted);
                                    _playerController.setMuted(_muted);
                                    _scheduleHideControls();
                                  },
                                ),
                                _HudIconButton(
                                  icon: _zoomToFill
                                      ? Icons.fit_screen_rounded
                                      : Icons.aspect_ratio_rounded,
                                  onTap: () {
                                    setState(() => _zoomToFill = !_zoomToFill);
                                    _playerController
                                        .setZoomToFill(_zoomToFill);
                                    _scheduleHideControls();
                                  },
                                ),
                                if (isFullscreen)
                                  _HudIconButton(
                                    icon: _danmakuEnabled
                                        ? Icons.subtitles_rounded
                                        : Icons.subtitles_off_outlined,
                                    onTap: () {
                                      setState(() =>
                                          _danmakuEnabled = !_danmakuEnabled);
                                      if (!_danmakuEnabled) {
                                        _scrollingDanmaku.clear();
                                      }
                                      _scheduleHideControls();
                                    },
                                  ),
                                const Spacer(),
                                if (_options.lines.isNotEmpty)
                                  _HudPill(
                                    label: _currentQualityLabel,
                                    onTap: () {
                                      _scheduleHideControls();
                                      _openQualitySheet(context);
                                    },
                                  ),
                                const SizedBox(width: 6),
                                _HudIconButton(
                                  icon: Icons.tune_rounded,
                                  onTap: () {
                                    _scheduleHideControls();
                                    _openDanmakuSettingsSheet(context);
                                  },
                                ),
                                _HudIconButton(
                                  icon: isFullscreen
                                      ? Icons.fullscreen_exit_rounded
                                      : Icons.fullscreen_rounded,
                                  onTap: () => _setFullscreen(!_fullscreen),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPortraitHeader(BuildContext context) {
    final ctrl = widget.controller;
    final followed = ctrl.isFollowed(widget.streamer);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        children: [
          Row(
            children: [
              StreamerAvatar(
                streamer: widget.streamer,
                size: 44,
                showLiveRing: true,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.streamer.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        PlatformIcon(
                          platform: widget.streamer.platform,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          widget.streamer.platform.label,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (widget.streamer.viewerText.isNotEmpty) ...[
                          Text(
                            ' · ${widget.streamer.viewerText} 人气',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton.icon(
                onPressed: () => ctrl.toggleFollow(widget.streamer),
                icon: Icon(
                  followed
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 16,
                ),
                label: Text(followed ? '已关注' : '关注'),
                style: FilledButton.styleFrom(
                  backgroundColor: followed
                      ? (isDark
                          ? Colors.white.withAlpha(24)
                          : Colors.black.withAlpha(14))
                      : Theme.of(context).colorScheme.primary,
                  foregroundColor: followed
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onPrimary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Minimalist status & quick action strip
          Row(
            children: [
              _DanmakuStatusPill(phase: _danmakuPhase),
              const Spacer(),
              if (_options.lines.isNotEmpty)
                _CompactActionPill(
                  icon: Icons.hd_outlined,
                  label: _currentQualityLabel,
                  onTap: () => _openQualitySheet(context),
                ),
              const SizedBox(width: 8),
              _CompactActionPill(
                icon: Icons.tune_rounded,
                label: '弹幕',
                onTap: () => _openDanmakuSettingsSheet(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPortraitDanmakuList(BuildContext context) {
    final fontSize = 13.5 * widget.controller.danmakuFontScale;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_messages.isEmpty) {
      return Center(
        child: Text(
          _danmakuPhase == 'Ready' ? '等待实时弹幕…' : '正在连接实时弹幕通道…',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    return Stack(
      children: [
        ListView.separated(
          controller: _chatScrollController,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: _messages.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final msg = _messages[index];
            return GestureDetector(
              onLongPress: () => _promptBlockFromMessage(context, msg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withAlpha(16)
                          : Colors.black.withAlpha(10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      msg.user.isNotEmpty ? msg.user : '观众',
                      style: TextStyle(
                        fontSize: fontSize - 1.5,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Text(
                        msg.content,
                        style: TextStyle(
                          fontSize: fontSize,
                          height: 1.38,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withAlpha(
                                (widget.controller.danmakuOpacity * 255)
                                    .round(),
                              ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        if (!_autoScrollChat)
          Positioned(
            right: 16,
            bottom: 18,
            child: FilledButton.tonalIcon(
              onPressed: () {
                setState(() => _autoScrollChat = true);
                if (_chatScrollController.hasClients) {
                  _chatScrollController.animateTo(
                    _chatScrollController.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOut,
                  );
                }
              },
              icon: const Icon(Icons.arrow_downward_rounded, size: 16),
              label: const Text('回到底部'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _promptBlockFromMessage(BuildContext context, DanmakuMessage msg) {
    final textCtrl = TextEditingController(text: msg.content);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('添加弹幕屏蔽词'),
        content: TextField(
          controller: textCtrl,
          decoration: const InputDecoration(
            hintText: '输入要屏蔽的关键词',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              widget.controller.addBlockKeyword(textCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('屏蔽'),
          ),
        ],
      ),
    );
  }

  void _openQualitySheet(BuildContext context) {
    if (_options.lines.isEmpty) return;
    String activeLineId = _selectedLineId ?? _options.lines.first.id;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentLine = _options.lines.firstWhere(
            (l) => l.id == activeLineId,
            orElse: () => _options.lines.first,
          );
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('线路选择', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _options.lines.map((line) {
                      final active = line.id == currentLine.id;
                      return ChoiceChip(
                        label: Text(line.label),
                        selected: active,
                        onSelected: (_) {
                          setModalState(() => activeLineId = line.id);
                          if (line.qualities.isEmpty) {
                            Navigator.pop(sheetCtx);
                            _resolveAndPlay(lineId: line.id, qualityId: null);
                          }
                        },
                      );
                    }).toList(),
                  ),
                  if (currentLine.qualities.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      '清晰度',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: currentLine.qualities.map((q) {
                        final active = currentLine.id == _selectedLineId &&
                            q.id == _selectedQualityId;
                        return ChoiceChip(
                          label: Text(q.label),
                          selected: active,
                          onSelected: (_) {
                            Navigator.pop(sheetCtx);
                            _resolveAndPlay(
                              lineId: currentLine.id,
                              qualityId: q.id,
                            );
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _openDanmakuSettingsSheet(BuildContext context) {
    final kwController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) => AnimatedBuilder(
        animation: widget.controller,
        builder: (_, __) {
          final ctrl = widget.controller;
          return SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                4,
                20,
                MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('弹幕显示设置', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  _SliderRow(
                    label: '竖屏字号',
                    valueText: '${(ctrl.danmakuFontScale * 100).round()}%',
                    value: ctrl.danmakuFontScale,
                    min: 0.85,
                    max: 1.3,
                    onChanged: (v) => ctrl.updateDanmakuSettings(fontScale: v),
                  ),
                  _SliderRow(
                    label: '横屏字号',
                    valueText:
                        '${(ctrl.landscapeDanmakuFontScale * 100).round()}%',
                    value: ctrl.landscapeDanmakuFontScale,
                    min: 0.85,
                    max: 2.0,
                    onChanged: (v) =>
                        ctrl.updateDanmakuSettings(landscapeFontScale: v),
                  ),
                  _SliderRow(
                    label: '不透明度',
                    valueText: '${(ctrl.danmakuOpacity * 100).round()}%',
                    value: ctrl.danmakuOpacity,
                    min: 0.35,
                    max: 1.0,
                    onChanged: (v) => ctrl.updateDanmakuSettings(opacity: v),
                  ),
                  _SliderRow(
                    label: '横屏显示区域',
                    valueText: '${(ctrl.danmakuAreaFraction * 100).round()}%',
                    value: ctrl.danmakuAreaFraction,
                    min: 0.25,
                    max: 1.0,
                    onChanged: (v) =>
                        ctrl.updateDanmakuSettings(areaFraction: v),
                  ),
                  const SizedBox(height: 12),
                  Text('关键词屏蔽', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: kwController,
                          decoration: InputDecoration(
                            hintText: '输入屏蔽关键词',
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onSubmitted: (v) {
                            ctrl.addBlockKeyword(v);
                            kwController.clear();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          ctrl.addBlockKeyword(kwController.text);
                          kwController.clear();
                        },
                        child: const Text('添加'),
                      ),
                    ],
                  ),
                  if (ctrl.danmuBlockKeywords.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: ctrl.danmuBlockKeywords
                          .map(
                            (kw) => InputChip(
                              label: Text(kw),
                              onDeleted: () => ctrl.removeBlockKeyword(kw),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      icon: Icon(icon, color: color, size: 22),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withAlpha(68),
        minimumSize: const Size(38, 38),
      ),
    );
  }
}

class _HudPill extends StatelessWidget {
  const _HudPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(115),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: Colors.white.withAlpha(55), width: 0.8),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _DanmakuStatusPill extends StatelessWidget {
  const _DanmakuStatusPill({required this.phase});
  final String phase;

  @override
  Widget build(BuildContext context) {
    final (Color dot, String text) = switch (phase) {
      'Ready' => (Colors.green, '实时弹幕已连接'),
      'Reconnecting' => (Colors.orange, '弹幕重连中…'),
      'Degraded' => (DtvColors.liveRed, '弹幕通道受限'),
      _ => (Colors.blueGrey, '正在连接弹幕…'),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _CompactActionPill extends StatelessWidget {
  const _CompactActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? Colors.white.withAlpha(16) : Colors.black.withAlpha(10),
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15),
              const SizedBox(width: 5),
              Text(
                label,
                style:
                    const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const Spacer(),
            Text(valueText, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
