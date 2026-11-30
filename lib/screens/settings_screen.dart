import 'package:flutter/material.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.onOpenSync,
  });

  final DtvController controller;
  final VoidCallback onOpenSync;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _keywordInput = TextEditingController();

  @override
  void dispose() {
    _keywordInput.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('设置与主题')),
      body: AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final ctrl = widget.controller;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
            children: [
              const _GroupTitle('Material You 外观'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '明暗模式',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<AppThemeMode>(
                          segments: AppThemeMode.values
                              .map(
                                (mode) => ButtonSegment<AppThemeMode>(
                                  value: mode,
                                  label: Text(mode.label),
                                ),
                              )
                              .toList(),
                          selected: {ctrl.themeMode},
                          onSelectionChanged: (s) => ctrl.setThemeMode(s.first),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Text(
                        '主题种子色（Material You 动态色阶）',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: AppSeedColor.values.map((seed) {
                          final active = ctrl.seedColor == seed;
                          return GestureDetector(
                            onTap: () => ctrl.setSeedColor(seed),
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: seed.color,
                                    shape: BoxShape.circle,
                                    border: active
                                        ? Border.all(
                                            color: scheme.onSurface,
                                            width: 2.6,
                                          )
                                        : null,
                                  ),
                                  child: active
                                      ? const Icon(
                                          Icons.check_rounded,
                                          color: Colors.white,
                                          size: 22,
                                        )
                                      : null,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  seed.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: active
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: active
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const _GroupTitle('弹幕外观'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Column(
                    children: [
                      _SettingSlider(
                        label: '竖屏弹幕字号',
                        valueText: '${(ctrl.danmakuFontScale * 100).round()}%',
                        value: ctrl.danmakuFontScale,
                        min: 0.85,
                        max: 1.3,
                        onChanged: (v) =>
                            ctrl.updateDanmakuSettings(fontScale: v),
                      ),
                      _SettingSlider(
                        label: '横屏滚动字号',
                        valueText:
                            '${(ctrl.landscapeDanmakuFontScale * 100).round()}%',
                        value: ctrl.landscapeDanmakuFontScale,
                        min: 0.85,
                        max: 2.0,
                        onChanged: (v) =>
                            ctrl.updateDanmakuSettings(landscapeFontScale: v),
                      ),
                      _SettingSlider(
                        label: '弹幕不透明度',
                        valueText: '${(ctrl.danmakuOpacity * 100).round()}%',
                        value: ctrl.danmakuOpacity,
                        min: 0.35,
                        max: 1.0,
                        onChanged: (v) =>
                            ctrl.updateDanmakuSettings(opacity: v),
                      ),
                      _SettingSlider(
                        label: '横屏显示区域',
                        valueText:
                            '${(ctrl.danmakuAreaFraction * 100).round()}%',
                        value: ctrl.danmakuAreaFraction,
                        min: 0.25,
                        max: 1.0,
                        onChanged: (v) =>
                            ctrl.updateDanmakuSettings(areaFraction: v),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),
              const _GroupTitle('弹幕关键词屏蔽'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _keywordInput,
                              decoration: InputDecoration(
                                hintText: '输入关键词后添加',
                                isDense: true,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onSubmitted: (v) {
                                ctrl.addBlockKeyword(v);
                                _keywordInput.clear();
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              ctrl.addBlockKeyword(_keywordInput.text);
                              _keywordInput.clear();
                            },
                            child: const Text('添加'),
                          ),
                        ],
                      ),
                      if (ctrl.danmuBlockKeywords.isNotEmpty) ...[
                        const SizedBox(height: 12),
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
              ),

              const SizedBox(height: 20),
              const _GroupTitle('账号与同步'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.tv_rounded),
                      title: const Text('B站登录态'),
                      subtitle: Text(
                        ctrl.bilibiliLoggedIn
                            ? '已登录，支持更高清晰度与完整弹幕'
                            : '未登录，点击通过网页登录',
                      ),
                      trailing: FilledButton.tonal(
                        onPressed: () async {
                          if (ctrl.bilibiliLoggedIn) {
                            await ctrl.logoutBilibili();
                          } else {
                            await ctrl.loginBilibili();
                          }
                        },
                        child: Text(ctrl.bilibiliLoggedIn ? '退出' : '登录'),
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.devices_rounded),
                      title: const Text('局域网数据同步'),
                      subtitle: const Text('与其他设备双向同步关注、分区与屏蔽词'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: widget.onOpenSync,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              const _GroupTitle('关于'),
              Card(
                child: ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/icons/app_icon.png',
                      width: 38,
                      height: 38,
                      errorBuilder: (_, __, ___) =>
                          const Icon(Icons.live_tv_rounded),
                    ),
                  ),
                  title: const Text('DTV Flutter'),
                  subtitle: const Text(
                    'Google Material 3 + 液态玻璃底栏 · 原生 Kotlin 与 Media3 内核',
                  ),
                  trailing: Text(
                    'v1.3.0 (3001)',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _SettingSlider extends StatelessWidget {
  const _SettingSlider({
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
            Text(label, style: Theme.of(context).textTheme.bodyMedium),
            const Spacer(),
            Text(
              valueText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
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
