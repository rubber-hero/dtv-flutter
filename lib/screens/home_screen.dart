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
  final PageController _heroController = PageController(viewportFraction: 0.9);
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
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return RefreshIndicator(
          onRefresh: ctrl.refreshFollowedStreamers,
          edgeOffset: 16,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Minimalist Apple TV top bar
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '关注',
                                style:
                                    Theme.of(context).textTheme.headlineMedium,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Container(
                                    width: 6.5,
                                    height: 6.5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: liveOnly.isNotEmpty
                                          ? DtvColors.liveRed
                                          : Theme.of(context)
                                              .colorScheme
                                              .outlineVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    ordered.isEmpty
                                        ? '聚合四大平台精彩直播'
                                        : '${liveOnly.length} 位正在直播 · 共 ${ordered.length} 位关注',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        _TopActionCircle(
                          icon: Icons.search_rounded,
                          tooltip: '搜索',
                          onTap: widget.onOpenSearch,
                        ),
                        const SizedBox(width: 8),
                        _TopActionCircle(
                          icon: Icons.devices_rounded,
                          tooltip: '局域网同步',
                          onTap: widget.onOpenSync,
                        ),
                        const SizedBox(width: 8),
                        _TopActionCircle(
                          icon: isDark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                          tooltip: '切换主题',
                          onTap: () => ctrl.cycleDayNight(
                            Theme.of(context).brightness,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _TopActionCircle(
                          icon: Icons.tune_rounded,
                          tooltip: '设置',
                          onTap: widget.onOpenSettings,
                        ),
                      ],
                    ),
                  ),
                ),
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
                // Quick live avatar rail (Apple TV / iOS stories style)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 98,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 6,
                      ),
                      scrollDirection: Axis.horizontal,
                      itemCount: ordered.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, index) {
                        if (index == ordered.length) {
                          return _ManageCircleTile(
                            onTap: () => _openReorderSheet(context),
                          );
                        }
                        final streamer = ordered[index];
                        final pinned = ctrl.isPinned(streamer);
                        return GestureDetector(
                          onTap: () => widget.onOpenPlayer(streamer),
                          onLongPress: () => _openStreamerActions(
                            context,
                            streamer,
                          ),
                          child: SizedBox(
                            width: 64,
                            child: Column(
                              children: [
                                Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Opacity(
                                      opacity: streamer.isLive ? 1.0 : 0.45,
                                      child: StreamerAvatar(
                                        streamer: streamer,
                                        size: 54,
                                        showLiveRing: true,
                                      ),
                                    ),
                                    Positioned(
                                      right: -1,
                                      bottom: -1,
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context)
                                              .scaffoldBackgroundColor,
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
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary,
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Icons.push_pin_rounded,
                                            size: 9,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onPrimary,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  streamer.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelMedium
                                      ?.copyWith(
                                        fontSize: 11,
                                        color: streamer.isLive
                                            ? Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                            : Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.color,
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

                // Featured Apple TV hero carousel for top live followed rooms
                if (heroItems.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 10),
                      child: Column(
                        children: [
                          SizedBox(
                            height: 204,
                            child: PageView.builder(
                              controller: _heroController,
                              itemCount: heroItems.length,
                              onPageChanged: (i) =>
                                  setState(() => _heroPage = i),
                              itemBuilder: (context, index) {
                                final s = heroItems[index];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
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
                                  margin:
                                      const EdgeInsets.symmetric(horizontal: 3),
                                  height: 5,
                                  width: active ? 18 : 5,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? Theme.of(context).colorScheme.primary
                                        : Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withAlpha(46),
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
                ],

                // Live followed grid section
                if (liveOnly.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(
                      title: '正在直播',
                      trailing: '${liveOnly.length} 个直播间',
                      onTrailingTap: () => _openReorderSheet(context),
                    ),
                  ),
                  _buildStreamerGrid(context, liveOnly),
                ],

                // Offline followed grid section
                if (offlineOnly.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(
                      title: '暂未开播',
                      trailing: '${offlineOnly.length} 位',
                    ),
                  ),
                  _buildStreamerGrid(context, offlineOnly),
                ],

                // Space for floating dock
                const SliverToBoxAdapter(child: SizedBox(height: 112)),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildStreamerGrid(BuildContext context, List<Streamer> items) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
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
              crossAxisSpacing: 14,
              mainAxisSpacing: 18,
              childAspectRatio: 1.04,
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
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  StreamerAvatar(streamer: streamer, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          streamer.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${streamer.platform.label} · 房间 ${streamer.roomId}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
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
                leading: const Icon(
                  Icons.heart_broken_outlined,
                  color: DtvColors.liveRed,
                ),
                title: const Text(
                  '取消关注',
                  style: TextStyle(color: DtvColors.liveRed),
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
      showDragHandle: true,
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
                        '长按右侧手柄拖拽排序',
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

class _TopActionCircle extends StatelessWidget {
  const _TopActionCircle({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark
            ? Colors.white.withAlpha(18)
            : Colors.black.withAlpha(12),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.trailing,
    this.onTrailingTap,
  });

  final String title;
  final String trailing;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
      child: Row(
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const Spacer(),
          GestureDetector(
            onTap: onTrailingTap,
            child: Text(
              trailing,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _ManageCircleTile extends StatelessWidget {
  const _ManageCircleTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 64,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? Colors.white.withAlpha(14)
                    : Colors.black.withAlpha(10),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withAlpha(24)
                      : Colors.black.withAlpha(16),
                ),
              ),
              child: const Icon(Icons.swap_vert_rounded, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              '排序',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ],
        ),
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
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: theme.colorScheme.primary.withAlpha(isDark ? 36 : 22),
            ),
            child: Icon(
              Icons.live_tv_rounded,
              size: 36,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            '你的私人直播客厅',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            '关注斗鱼、虎牙、抖音与 B站 主播后，\n开播动态和精选画面将自动汇集于此。',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.textTheme.bodySmall?.color,
            ),
          ),
          const SizedBox(height: 28),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: PlatformType.values.map((p) {
              return ActionChip(
                avatar: PlatformIcon(platform: p, size: 18),
                label: Text('探索 ${p.label}'),
                onPressed: () => onJumpToPlatform(p),
                side: BorderSide(
                  color: isDark
                      ? Colors.white.withAlpha(24)
                      : Colors.black.withAlpha(14),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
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
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: onOpenSync,
                icon: const Icon(Icons.devices_rounded, size: 18),
                label: const Text('局域网导入'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
