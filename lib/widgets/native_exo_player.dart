import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

class NativeExoPlayerController {
  MethodChannel? _channel;
  String? _pendingUrl;
  bool? _pendingZoomToFill;
  bool? _pendingMuted;

  ValueChanged<bool>? onBufferingChanged;
  ValueChanged<bool>? onPlayingChanged;
  VoidCallback? onFirstFrame;
  ValueChanged<double>? onVideoAspectRatio;
  ValueChanged<String>? onError;

  void _attach(int viewId) {
    _channel = MethodChannel('dtv.mobile/exo_player_$viewId');
    _channel!.setMethodCallHandler(_handleNativeCall);
    if (_pendingZoomToFill != null) {
      setZoomToFill(_pendingZoomToFill!);
      _pendingZoomToFill = null;
    }
    if (_pendingMuted != null) {
      setMuted(_pendingMuted!);
      _pendingMuted = null;
    }
    if (_pendingUrl != null && _pendingUrl!.isNotEmpty) {
      setUrl(_pendingUrl!);
      _pendingUrl = null;
    }
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    switch (call.method) {
      case 'onBuffering':
        onBufferingChanged?.call((call.arguments as bool?) ?? false);
      case 'onPlaying':
        onPlayingChanged?.call((call.arguments as bool?) ?? false);
      case 'onFirstFrame':
        onFirstFrame?.call();
      case 'onVideoAspectRatio':
        final ratio = (call.arguments as num?)?.toDouble();
        if (ratio != null && ratio > 0) {
          onVideoAspectRatio?.call(ratio);
        }
      case 'onError':
        onError?.call((call.arguments as String?) ?? '播放失败');
    }
  }

  Future<void> setUrl(String url) async {
    if (_channel == null) {
      _pendingUrl = url;
      return;
    }
    await _channel!.invokeMethod('setUrl', {'url': url});
  }

  Future<void> setZoomToFill(bool zoom) async {
    if (_channel == null) {
      _pendingZoomToFill = zoom;
      return;
    }
    await _channel!.invokeMethod('setZoomToFill', {'zoomToFill': zoom});
  }

  Future<void> setMuted(bool muted) async {
    if (_channel == null) {
      _pendingMuted = muted;
      return;
    }
    await _channel!.invokeMethod('setMuted', {'muted': muted});
  }

  Future<void> reload() async {
    await _channel?.invokeMethod('reload');
  }

  Future<void> pause() async {
    await _channel?.invokeMethod('pause');
  }

  Future<void> play() async {
    await _channel?.invokeMethod('play');
  }

  void dispose() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
  }
}

class NativeExoPlayer extends StatelessWidget {
  const NativeExoPlayer({
    super.key,
    required this.controller,
    required this.initialUrl,
    this.zoomToFill = false,
    this.muted = false,
  });

  final NativeExoPlayerController controller;
  final String initialUrl;
  final bool zoomToFill;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.live_tv_rounded, color: Colors.white54, size: 42),
            const SizedBox(height: 10),
            Text(
              'Media3 原生播放器将在 Android 真机运行',
              style: TextStyle(color: Colors.white.withAlpha(170), fontSize: 13),
            ),
          ],
        ),
      );
    }

    const viewType = 'dtv.mobile/exo_player';
    final creationParams = <String, dynamic>{
      'url': initialUrl,
      'zoomToFill': zoomToFill,
      'muted': muted,
    };

    return PlatformViewLink(
      viewType: viewType,
      surfaceFactory: (context, platformController) {
        return AndroidViewSurface(
          controller: platformController as AndroidViewController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        );
      },
      onCreatePlatformView: (params) {
        final viewController = PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: viewType,
          layoutDirection: TextDirection.ltr,
          creationParams: creationParams,
          creationParamsCodec: const StandardMessageCodec(),
          onFocus: () => params.onFocusChanged(true),
        );
        viewController.addOnPlatformViewCreatedListener((id) {
          params.onPlatformViewCreated(id);
          controller._attach(id);
        });
        viewController.create();
        return viewController;
      },
    );
  }
}
