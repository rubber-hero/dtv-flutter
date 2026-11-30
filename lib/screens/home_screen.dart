import 'package:flutter/material.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';
import '../theme/dtv_theme.dart';
import '../widgets/streamer_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenPlayer,
    required this.onOpenSearch,
    required this.onOpenSync,
    required this.onOpenSettings,
    required this.onJumpToPlatform,
  });

  final DtvController controller;
  final ValueChanged<Streamer> onOpenPlayer;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenSettings;
  final ValueChanged<PlatformType> onJumpToPlatform;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final PageController _heroController = PageController(viewportFraction: 0.92);
  int _heroPage = 0;

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final ordered = ctrl.orderedFollowedStreamers;
        final liveOnly = ordered.where((s) => s.isLive).toList();
        final offlineOnly = ordered.where((s) => !s.isLive).toList();
        final heroItems = liveOnly.take(5).toList();
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final isDark = theme.brightness == Brightness.dark;

        return Scaffold(
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 84),
            child: FloatingActionButton.extended(
              onPressed: widget.onOpenSearch,
              icon: const Icon(Icons.search_rounded),
              label: const Text('搜索'),
            ),
          ),
          body: RefreshIndicator(
            onRefresh: ctrl.refreshFollowedStreamers,
            edgeOffset: 100,
            child: CustomScrollView(
              slivers: [
                // Authentic Material 3 Medium collapsing app bar with tonal scroll tint
                SliverAppBar.medium(
                  title: const Text('关注'),
                  actions: [
                    IconButton.filledTonal(
                      tooltip: '局域网同步',
                      onPressed: widget.onOpenSync,
                      icon: const Icon(Icons.devices_rounded, size: 20),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filledTonal(
                      tooltip: '切换日夜模式',
                      onPressed: () => ctrl.cycleDayNight(theme.brightness),
                      icon: Icon(
                        isDark
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filledTonal(
                      tooltip: '设置与主题',
                      onPressed: widget.onOpenSettings,
                      icon: const Icon(Icons.palette_outlined, size: 20),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),

                if (ordered.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _EmptyHomeGuide(
                      onJumpToPlatform: widget.onJumpToPlatform,
                      onOpenSync: widget.onOpenSync,
                      onOpenSearch: widget.onOpenSearch,
                    ),
                  )
                else ...[
                  // Summary status chip banner
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: liveOnly.isNotEmpty
                                        ? DtvColors.liveRed
                                        : scheme.onSecondaryContainer
                                            .withAlpha(110),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  '${liveOnly.length} 位正在直播 · 共 ${ordered.length} 位关注',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSecondaryContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () => _openReorderSheet(context),
                            icon: const Icon(Icons.swap_vert_rounded, size: 18),
                            label: const Text('排序'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Quick followed avatar rail
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 94,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        scrollDirection: Axis.horizontal,
                        itemCount: ordered.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final streamer = ordered[index];
                          final pinned = ctrl.isPinned(streamer);
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => widget.onOpenPlayer(streamer),
                            onLongPress: () =>
                                _openStreamerActions(context, streamer),
                            child: SizedBox(
                              width: 64,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      Opacity(
                                        opacity: streamer.isLive ? 1.0 : 0.45,
                                        child: StreamerAvatar(
                                          streamer: streamer,
                                          size: 52,
                                          showLiveRing: true,
                                        ),
                                      ),
                                      Positioned(
                                        right: -1,
                                        bottom: -1,
                                        child: Container(
                                          padding: const EdgeInsets.all(2),
                                          decoration: BoxDecoration(
                                            color: scheme.surface,
                                            shape: BoxShape.circle,
                                          ),
                                          child: PlatformIcon(
                                            platform: streamer.platform,
                                            size: 15,
                                          ),
                                        ),
                                      ),
                                      if (pinned)
                                        Positioned(
                                          left: -2,
                                          top: -2,
                                          child: Container(
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: scheme.primaryContainer,
                                              shape: BoxShape.circle,
                                            ),
                                            child: Icon(
                                              Icons.push_pin_rounded,
                                              size: 10,
                                              color: scheme.onPrimaryContainer,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    streamer.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        theme.textTheme.labelSmall?.copyWith(
                                      color: streamer.isLive
                                          ? scheme.onSurface
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // M3 Featured Carousel
                  if (heroItems.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 8),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 196,
                              child: PageView.builder(
                                controller: _heroController,
                                itemCount: heroItems.length,
                                onPageChanged: (i) =>
                                    setState(() => _heroPage = i),
                                itemBuilder: (context, index) {
                                  final s = heroItems[index];
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                    ),
                                    child: FeaturedHeroCard(
                                      streamer: s,
                                      onTap: () => widget.onOpenPlayer(s),
                                    ),
                                  );
                                },
                              ),
                            ),
                            if (heroItems.length > 1) ...[
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(heroItems.length, (i) {
                                  final active = i == _heroPage;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    height: 6,
                                    width: active ? 20 : 6,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? scheme.primary
                                          : scheme.surfaceContainerHighest,
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                  if (liveOnly.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: _SectionHeader(
                        title: '正在直播',
                        trailing: '${liveOnly.length} 个直播间',
                      ),
                    ),
                    _buildStreamerGrid(context, liveOnly),
                  ],

                  if (offlineOnly.isNotEmpty) ...[
                    SliverToBoxAdapter(
                      child: _SectionHeader(
                        title: '暂未开播',
                        trailing: '${offlineOnly.length} 位',
                      ),
                    ),
                    _buildStreamerGrid(context, offlineOnly),
                  ],

                  const SliverToBoxAdapter(child: SizedBox(height: 156)),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStreamerGrid(BuildContext context, List<Streamer> items) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverLayoutBuilder(
        builder: (context, constraints) {
          final cols = constraints.crossAxisExtent >= 840
              ? 4
              : constraints.crossAxisExtent >= 560
                  ? 3
                  : 2;
          return SliverGrid(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final streamer = items[index];
                return StreamerCard(
                  streamer: streamer,
                  showPlatformBadge: true,
                  pinned: widget.controller.isPinned(streamer),
                  followed: true,
                  onTap: () => widget.onOpenPlayer(streamer),
                  onLongPress: () => _openStreamerActions(context, streamer),
                );
              },
              childCount: items.length,
            ),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.96,
            ),
          );
        },
      ),
    );
  }

  void _openStreamerActions(BuildContext context, Streamer streamer) {
    final ctrl = widget.controller;
    final pinned = ctrl.isPinned(streamer);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: StreamerAvatar(streamer: streamer, size: 42),
                title: Text(streamer.name),
                subtitle: Text('${streamer.platform.label} · 房间 ${streamer.roomId}'),
              ),
              const Divider(),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: const Icon(Icons.play_circle_outline_rounded),
                title: const Text('进入直播间'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  widget.onOpenPlayer(streamer);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: Icon(
                  pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                ),
                title: Text(pinned ? '取消置顶' : '置顶到最前'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ctrl.togglePin(streamer);
                },
              ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                leading: Icon(
                  Icons.heart_broken_outlined,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  '取消关注',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                onTap: () {
                  Navigator.pop(sheetContext);
                  ctrl.toggleFollow(streamer);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openReorderSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.68,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        builder: (_, scrollController) => AnimatedBuilder(
          animation: widget.controller,
          builder: (_, __) {
            final list = widget.controller.followedStreamers;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Row(
                    children: [
                      Text(
                        '管理关注顺序',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Spacer(),
                      Text(
                        '长按右侧手柄拖拽',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ReorderableListView.builder(
                    scrollController: scrollController,
                    itemCount: list.length,
                    onReorder: (oldIndex, newIndex) {
                      final target =
                          newIndex > oldIndex ? newIndex - 1 : newIndex;
                      widget.controller.moveFollowed(oldIndex, target);
                    },
                    itemBuilder: (_, index) {
                      final s = list[index];
                      final pinned = widget.controller.isPinned(s);
                      return ListTile(
                        key: ValueKey(s.key),
                        leading: StreamerAvatar(streamer: s, size: 38),
                        title: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '${s.platform.label} · ${s.isLive ? "直播中" : "未开播"}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                pinned
                                    ? Icons.push_pin_rounded
                                    : Icons.push_pin_outlined,
                                size: 20,
                                color: pinned
                                    ? Theme.of(context).colorScheme.primary
                                    : null,
                              ),
                              onPressed: () => widget.controller.togglePin(s),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: const Padding(
                                padding: EdgeInsets.all(6),
                                child: Icon(Icons.drag_handle_rounded),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});
  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Row(
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          Text(
            trailing,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHomeGuide extends StatelessWidget {
  const _EmptyHomeGuide({
    required this.onJumpToPlatform,
    required this.onOpenSync,
    required this.onOpenSearch,
  });

  final ValueChanged<PlatformType> onJumpToPlatform;
  final VoidCallback onOpenSync;
  final VoidCallback onOpenSearch;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 96),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: scheme.primaryContainer,
            ),
            child: Icon(
              Icons.live_tv_rounded,
              size: 38,
              color: scheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '还没有关注的主播',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '从斗鱼、虎牙、抖音或 B站 发现喜欢的主播，\n也可以通过局域网一键导入原有关注列表。',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: PlatformType.values.map((p) {
              return ActionChip(
                avatar: PlatformIcon(platform: p, size: 18),
                label: Text('浏览 ${p.label}'),
                onPressed: () => onJumpToPlatform(p),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: onOpenSearch,
                icon: const Icon(Icons.search_rounded, size: 18),
                label: const Text('搜索主播'),
              ),
              const SizedBox(width: 12),
              FilledButton.tonalIcon(
                onPressed: onOpenSync,
                icon: const Icon(Icons.devices_rounded, size: 18),
                label: const Text('局域网导入'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
