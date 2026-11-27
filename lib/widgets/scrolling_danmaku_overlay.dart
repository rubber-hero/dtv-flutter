import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../models/dtv_models.dart';

class ScrollingDanmakuController {
  void Function(DanmakuMessage message)? _onEmit;
  VoidCallback? _onClear;

  void emit(DanmakuMessage message) => _onEmit?.call(message);
  void clear() => _onClear?.call();
}

class ScrollingDanmakuOverlay extends StatefulWidget {
  const ScrollingDanmakuOverlay({
    super.key,
    required this.controller,
    required this.enabled,
    required this.fontSize,
    required this.opacity,
    required this.areaFraction,
  });

  final ScrollingDanmakuController controller;
  final bool enabled;
  final double fontSize;
  final double opacity;
  final double areaFraction;

  @override
  State<ScrollingDanmakuOverlay> createState() =>
      _ScrollingDanmakuOverlayState();
}

class _ScrollingDanmakuOverlayState extends State<ScrollingDanmakuOverlay>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final List<_ActiveDanmaku> _active = [];
  Duration _lastElapsed = Duration.zero;
  double _width = 0;
  double _height = 0;
  int _nextId = 0;

  @override
  void initState() {
    super.initState();
    widget.controller._onEmit = _addMessage;
    widget.controller._onClear = _clear;
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void didUpdateWidget(covariant ScrollingDanmakuOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._onEmit = null;
      oldWidget.controller._onClear = null;
      widget.controller._onEmit = _addMessage;
      widget.controller._onClear = _clear;
    }
    if (!widget.enabled && _active.isNotEmpty) {
      _active.clear();
    }
  }

  @override
  void dispose() {
    widget.controller._onEmit = null;
    widget.controller._onClear = null;
    _ticker.dispose();
    super.dispose();
  }

  void _clear() {
    if (_active.isNotEmpty) {
      setState(() => _active.clear());
    }
  }

  void _addMessage(DanmakuMessage message) {
    if (!widget.enabled || _width <= 0 || _height <= 0) return;
    if (_active.length > 64) {
      _active.removeAt(0);
    }

    final trackHeight = widget.fontSize * 1.48;
    final usableHeight = (_height * widget.areaFraction.clamp(0.25, 1.0))
        .clamp(trackHeight, _height);
    final trackCount = math.max(1, (usableHeight / trackHeight).floor());

    // Measure text width for collision-free lane allocation
    final tp = TextPainter(
      text: TextSpan(
        text: message.content,
        style: TextStyle(
          fontSize: widget.fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();

    final textWidth = tp.width + 18;
    final speed = (108 + math.min(textWidth * 0.22, 80)).toDouble();

    int chosenTrack = 0;
    double bestGap = -1e9;
    for (int lane = 0; lane < trackCount; lane++) {
      double rightMostEdge = -1e9;
      for (final item in _active) {
        if (item.track == lane) {
          final edge = item.x + item.width;
          if (edge > rightMostEdge) rightMostEdge = edge;
        }
      }
      final gap = _width - rightMostEdge;
      if (gap >= 28) {
        chosenTrack = lane;
        bestGap = gap;
        break;
      }
      if (gap > bestGap) {
        bestGap = gap;
        chosenTrack = lane;
      }
    }

    _active.add(
      _ActiveDanmaku(
        id: _nextId++,
        text: message.content,
        color: message.parsedColor ?? Colors.white,
        track: chosenTrack,
        x: _width + 12,
        y: 8 + chosenTrack * trackHeight,
        width: textWidth,
        speedPxPerSec: speed,
      ),
    );
  }

  void _onTick(Duration elapsed) {
    final dtMs = (elapsed - _lastElapsed).inMilliseconds;
    _lastElapsed = elapsed;
    if (!widget.enabled || _active.isEmpty || dtMs <= 0) return;

    final dt = (dtMs / 1000.0).clamp(0.0, 0.05);
    for (final item in _active) {
      item.x -= item.speedPxPerSec * dt;
    }
    _active.removeWhere((item) => item.x + item.width < -24);
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          _width = constraints.maxWidth;
          _height = constraints.maxHeight;
          return ClipRect(
            child: Opacity(
              opacity: widget.opacity.clamp(0.35, 1.0),
              child: Stack(
                children: _active.map((item) {
                  return Positioned(
                    key: ValueKey(item.id),
                    left: item.x,
                    top: item.y,
                    child: Text(
                      item.text,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: item.color,
                        fontSize: widget.fontSize,
                        fontWeight: FontWeight.w600,
                        shadows: const [
                          Shadow(
                            color: Color(0xCC000000),
                            blurRadius: 3.5,
                            offset: Offset(0, 1),
                          ),
                          Shadow(
                            color: Color(0xAA000000),
                            blurRadius: 1.5,
                            offset: Offset(1, 0),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ActiveDanmaku {
  _ActiveDanmaku({
    required this.id,
    required this.text,
    required this.color,
    required this.track,
    required this.x,
    required this.y,
    required this.width,
    required this.speedPxPerSec,
  });

  final int id;
  final String text;
  final Color color;
  final int track;
  double x;
  final double y;
  final double width;
  final double speedPxPerSec;
}
