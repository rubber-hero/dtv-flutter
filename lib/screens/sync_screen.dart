import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.controller});
  final DtvController controller;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final TextEditingController _targetInput = TextEditingController();

  LanSyncServerInfo? _serverInfo;
  bool _togglingServer = false;

  List<LanSyncPeer> _peers = [];
  bool _discovering = false;

  LanSyncManifestPreview? _preview;
  bool _previewing = false;
  bool _importing = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _loadServerStatus();
    _discoverPeers();
  }

  @override
  void dispose() {
    _targetInput.dispose();
    super.dispose();
  }

  Future<void> _loadServerStatus() async {
    final status = await widget.controller.bridge.getLanSyncServerStatus();
    if (mounted) setState(() => _serverInfo = status);
  }

  Future<void> _toggleServer() async {
    setState(() {
      _togglingServer = true;
      _statusMessage = null;
    });
    try {
      if (_serverInfo == null) {
        final info = await widget.controller.bridge.startLanSyncServer();
        if (mounted) setState(() => _serverInfo = info);
      } else {
        await widget.controller.bridge.stopLanSyncServer();
        if (mounted) setState(() => _serverInfo = null);
      }
    } catch (e) {
      if (mounted) setState(() => _statusMessage = '共享服务操作失败：$e');
    } finally {
      if (mounted) setState(() => _togglingServer = false);
    }
  }

  Future<void> _discoverPeers() async {
    setState(() => _discovering = true);
    try {
      final list = await widget.controller.bridge.discoverLanSyncPeers();
      if (mounted) setState(() => _peers = list);
    } catch (_) {
      // Ignore mDNS errors silently when offline.
    } finally {
      if (mounted) setState(() => _discovering = false);
    }
  }

  Future<void> _scanQr() async {
    final scanned = await widget.controller.bridge.scanQrCode();
    if (!mounted || scanned == null || scanned.isEmpty) return;
    _targetInput.text = scanned;
    await _fetchPreview(scanned);
  }

  Future<void> _fetchPreview([String? overrideInput]) async {
    final target = (overrideInput ?? _targetInput.text).trim();
    if (target.isEmpty) return;
    setState(() {
      _previewing = true;
      _statusMessage = null;
      _preview = null;
    });
    try {
      final manifest =
          await widget.controller.bridge.fetchLanSyncManifest(target);
      if (mounted) setState(() => _preview = manifest);
    } catch (e) {
      if (mounted) setState(() => _statusMessage = '无法连接设备：$e');
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  Future<void> _importNow() async {
    final target = _targetInput.text.trim();
    if (target.isEmpty) return;
    setState(() {
      _importing = true;
      _statusMessage = null;
    });
    try {
      final summary =
          await widget.controller.bridge.importLanSyncFromUrl(target);
      await widget.controller.reloadStateFromNative();
      await widget.controller.refreshFollowedStreamers();
      if (!mounted) return;
      if (summary != null) {
        setState(() {
          _statusMessage =
              '增量同步成功：新增 ${summary.addedFollowedStreamers} 位主播、${summary.addedSubscribedPartitions} 个分区、${summary.addedDanmuBlockKeywords} 个屏蔽词';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _statusMessage = '导入失败：$e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shareUrl = _serverInfo?.preferredShareUrl;

    return Scaffold(
      appBar: AppBar(title: const Text('局域网同步')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            '与 DTV 桌面端或其他手机在同一局域网内安全增量同步关注列表、已订阅分区和弹幕屏蔽词。',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 18),

          // Share from this device card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.share_rounded, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '共享本机数据',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _togglingServer ? null : _toggleServer,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        child: Text(
                          _togglingServer
                              ? '处理中…'
                              : (_serverInfo == null ? '开启共享' : '停止共享'),
                        ),
                      ),
                    ],
                  ),
                  if (_serverInfo != null && shareUrl != null) ...[
                    const SizedBox(height: 18),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: QrImageView(
                          data: shareUrl,
                          version: QrVersions.auto,
                          size: 184,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: shareUrl));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('已复制局域网共享地址'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                shareUrl,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            const Icon(Icons.copy_rounded, size: 16),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Import from another device card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.download_rounded, size: 20),
                      const SizedBox(width: 8),
                      Text(
                        '从其他设备导入',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: '重新发现局域网设备',
                        onPressed: _discovering ? null : _discoverPeers,
                        icon: _discovering
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.radar_rounded, size: 20),
                      ),
                    ],
                  ),
                  if (_peers.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _peers.map((peer) {
                        return ActionChip(
                          avatar: const Icon(Icons.computer_rounded, size: 16),
                          label: Text('${peer.host}:${peer.port}'),
                          onPressed: () {
                            _targetInput.text = peer.importTarget;
                            _fetchPreview(peer.importTarget);
                          },
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 14),
                  TextField(
                    controller: _targetInput,
                    decoration: InputDecoration(
                      hintText: '输入 IP（如 192.168.1.8）或完整 URL',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      suffixIcon: IconButton(
                        tooltip: '扫码导入',
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        onPressed: _scanQr,
                      ),
                    ),
                    onSubmitted: (_) => _fetchPreview(),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _previewing ? null : _fetchPreview,
                          child: Text(_previewing ? '检测中…' : '预览数据'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: _importing ? null : _importNow,
                          child: Text(_importing ? '同步中…' : '增量导入'),
                        ),
                      ),
                    ],
                  ),
                  if (_preview != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        '来源：${_preview!.client}  ·  关注主播 ${_preview!.followedStreamers} 位  ·  自定义分区 ${_preview!.customCategories} 个',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _statusMessage!,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
