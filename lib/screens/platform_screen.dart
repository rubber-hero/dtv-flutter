import 'package:flutter/material.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';
import '../widgets/streamer_card.dart';

class PlatformScreen extends StatefulWidget {
  const PlatformScreen({
    super.key,
    required this.platform,
    required this.controller,
    required this.onOpenPlayer,
    required this.onOpenSearch,
  });

  final PlatformType platform;
  final DtvController controller;
  final ValueChanged<Streamer> onOpenPlayer;
  final VoidCallback onOpenSearch;

  @override
  State<PlatformScreen> createState() => _PlatformScreenState();
}

class _PlatformScreenState extends State<PlatformScreen>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  List<CategoryGroup> _groups = [];
  CategoryGroup? _selectedGroup;
  CategoryItem? _selectedCategory;

  List<DouyuCate3> _douyuCate3List = [];
  DouyuCate3? _selectedDouyuCate3;

  List<Streamer> _rooms = [];
  bool _loadingCategories = true;
  bool _loadingRooms = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  int _page = 1;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadCategories();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_loadingMore || _loadingRooms || !_hasMore) return;
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.pixels >= pos.maxScrollExtent - 380) {
      _loadRooms(reset: false);
    }
  }

  Future<void> _loadCategories({bool forceRefresh = false}) async {
    setState(() {
      _loadingCategories = true;
      _error = null;
    });
    try {
      final groups = await widget.controller.getCategories(
        widget.platform,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      _groups = groups;
      if (groups.isNotEmpty) {
        final subscribed =
            widget.controller.subscribedForPlatform(widget.platform);
        CategoryItem? initial;
        CategoryGroup? initialGroup;
        if (subscribed.isNotEmpty) {
          final firstSub = subscribed.first;
          for (final g in groups) {
            for (final item in g.children) {
              if (item.partitionId == firstSub.id) {
                initial = item;
                initialGroup = g;
                break;
              }
            }
            if (initial != null) break;
          }
        }
        _selectedGroup = initialGroup ?? groups.first;
        _selectedCategory = initial ?? _selectedGroup!.children.first;
      }
      setState(() => _loadingCategories = false);
      if (_selectedCategory != null) {
        await _selectCategory(_selectedCategory!, reloadOnly: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCategories = false;
        _error = '加载分区失败：$e';
      });
    }
  }

  Future<void> _selectCategory(
    CategoryItem item, {
    CategoryGroup? group,
    bool reloadOnly = false,
  }) async {
    if (!reloadOnly &&
        _selectedCategory?.partitionId == item.partitionId &&
        _selectedDouyuCate3 == null) {
      return;
    }
    setState(() {
      if (group != null) _selectedGroup = group;
      _selectedCategory = item;
      _douyuCate3List = [];
      _selectedDouyuCate3 = null;
    });

    if (widget.platform == PlatformType.douyu) {
      _loadDouyuThreeCate(item.primaryParam);
    }
    await _loadRooms(reset: true);
  }

  Future<void> _loadDouyuThreeCate(String cate2Id) async {
    final list = await widget.controller.bridge.fetchDouyuThreeCate(cate2Id);
    if (!mounted || _selectedCategory?.primaryParam != cate2Id) return;
    setState(() => _douyuCate3List = list);
  }

  Future<void> _loadRooms({required bool reset}) async {
    final category = _selectedCategory;
    if (category == null) return;

    if (reset) {
      setState(() {
        _loadingRooms = true;
        _hasMore = true;
        _page = 1;
        _error = null;
      });
    } else {
      setState(() => _loadingMore = true);
    }

    try {
      final fetched = await widget.controller.bridge.fetchLiveList(
        category: category,
        page: _page,
        limit: 20,
        douyuCate3Id: _selectedDouyuCate3?.id,
      );
      if (!mounted) return;

      setState(() {
        if (reset) {
          _rooms = fetched;
        } else {
          final seen = _rooms.map((e) => e.key).toSet();
          for (final item in fetched) {
            if (seen.add(item.key)) _rooms.add(item);
          }
        }
        _hasMore = fetched.length >= 12;
        _page += 1;
        _loadingRooms = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingRooms = false;
        _loadingMore = false;
        _error = '加载直播列表失败：$e';
      });
    }
  }

  List<CategoryItem> _quickStripItems(bool simpleMode) {
    final subscribed = widget.controller.subscribedForPlatform(widget.platform);
    final byId = <String, CategoryItem>{};
    for (final g in _groups) {
      for (final c in g.children) {
        byId[c.partitionId] = c;
      }
    }

    final subItems = subscribed
        .map((p) => byId[p.id])
        .whereType<CategoryItem>()
        .toList();

    if (simpleMode && subItems.isNotEmpty) {
      return subItems;
    }

    final out = <CategoryItem>[...subItems];
    final seen = out.map((e) => e.partitionId).toSet();
    final groupItems = _selectedGroup?.children ?? const <CategoryItem>[];
    for (final c in groupItems) {
      if (seen.add(c.partitionId)) out.add(c);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final scheme = Theme.of(context).colorScheme;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final hasSub = ctrl.subscribedForPlatform(widget.platform).isNotEmpty;
        final simpleMode = ctrl.isSimpleMode(widget.platform);
        final stripItems = _quickStripItems(simpleMode);

        return RefreshIndicator(
          onRefresh: () => _loadRooms(reset: true),
          edgeOffset: 76,
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              // Material 3 pinned SliverAppBar with SearchBar pill trigger
              SliverAppBar(
                pinned: true,
                floating: true,
                titleSpacing: 16,
                title: Row(
                  children: [
                    PlatformIcon(platform: widget.platform, size: 24),
                    const SizedBox(width: 8),
                    Text(widget.platform.label),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Material(
                        color: scheme.surfaceContainerHigh,
                        shape: const StadiumBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: widget.onOpenSearch,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '搜索${widget.platform.label}主播',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w400,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                actions: [
                  if (widget.platform == PlatformType.bilibili)
                    _BilibiliAuthButton(controller: ctrl),
                  Tooltip(
                    message: hasSub
                        ? (simpleMode ? '退出简易模式' : '简易模式（仅看已订阅分区）')
                        : '先订阅分区后可开启简易模式',
                    child: IconButton(
                      onPressed: hasSub
                          ? () => ctrl.toggleSimpleMode(widget.platform)
                          : null,
                      icon: Icon(
                        simpleMode
                            ? Icons.grid_view_rounded
                            : Icons.grid_view_outlined,
                        color: simpleMode ? scheme.primary : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
              ),

              // M3 FilterChip partition strip + tonal All Partitions button
              if (!_loadingCategories && stripItems.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.only(left: 16, right: 8),
                            scrollDirection: Axis.horizontal,
                            itemCount: stripItems.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final item = stripItems[index];
                              final selected =
                                  _selectedCategory?.partitionId ==
                                      item.partitionId;
                              final subscribed =
                                  ctrl.isPartitionSubscribed(item);
                              return Center(
                                child: GestureDetector(
                                  onLongPress: () =>
                                      ctrl.togglePartitionSubscription(item),
                                  child: FilterChip(
                                    selected: selected,
                                    showCheckmark: !subscribed,
                                    avatar: subscribed
                                        ? Icon(
                                            Icons.star_rounded,
                                            size: 16,
                                            color: selected
                                                ? scheme.onSecondaryContainer
                                                : scheme.primary,
                                          )
                                        : null,
                                    label: Text(item.name),
                                    onSelected: (_) => _selectCategory(item),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (!simpleMode)
                          Padding(
                            padding: const EdgeInsets.only(right: 12, left: 4),
                            child: FilledButton.tonalIcon(
                              onPressed: () => _openCategorySheet(context),
                              icon: const Icon(Icons.tune_rounded, size: 16),
                              label: const Text('分区'),
                              style: FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              // Douyu 3rd-level sub-category ChoiceChips
              if (widget.platform == PlatformType.douyu &&
                  _douyuCate3List.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      scrollDirection: Axis.horizontal,
                      itemCount: _douyuCate3List.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final isAll = index == 0;
                        final c3 = isAll ? null : _douyuCate3List[index - 1];
                        final active = isAll
                            ? _selectedDouyuCate3 == null
                            : _selectedDouyuCate3?.id == c3?.id;
                        return Center(
                          child: ChoiceChip(
                            label: Text(isAll ? '全部' : c3!.name),
                            selected: active,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) {
                              setState(() => _selectedDouyuCate3 = c3);
                              _loadRooms(reset: true);
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 8)),

              // Content Grid / Skeleton / Error
              if (_loadingCategories || _loadingRooms)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const StreamerCardSkeleton(),
                      childCount: 8,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.96,
                    ),
                  ),
                )
              else if (_error != null && _rooms.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_off_rounded,
                            size: 44,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _loadRooms(reset: true),
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('重新加载'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (_rooms.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('当前分区暂无直播')),
                )
              else ...[
                SliverPadding(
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
                            final streamer = _rooms[index];
                            return StreamerCard(
                              streamer: streamer,
                              followed: ctrl.isFollowed(streamer),
                              onTap: () => widget.onOpenPlayer(streamer),
                              onLongPress: () {
                                ctrl.toggleFollow(streamer);
                                final followed = ctrl.isFollowed(streamer);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      followed
                                          ? '已关注 ${streamer.name}'
                                          : '已取消关注 ${streamer.name}',
                                    ),
                                    duration:
                                        const Duration(milliseconds: 1400),
                                  ),
                                );
                              },
                            );
                          },
                          childCount: _rooms.length,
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
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 20, 0, 114),
                    child: Center(
                      child: _loadingMore
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2.5),
                            )
                          : Text(
                              _hasMore ? '上拉加载更多' : '已经到底啦',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  void _openCategorySheet(BuildContext context) {
    if (_groups.isEmpty) return;
    int groupIdx = _selectedGroup == null
        ? 0
        : _groups
            .indexWhere((g) => g.id == _selectedGroup!.id)
            .clamp(0, _groups.length - 1);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentGroup = _groups[groupIdx];
          final scheme = Theme.of(context).colorScheme;
          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.72,
            minChildSize: 0.45,
            maxChildSize: 0.92,
            builder: (_, scrollController) => AnimatedBuilder(
              animation: widget.controller,
              builder: (_, __) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Row(
                      children: [
                        Text(
                          '${widget.platform.label}全部分区',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const Spacer(),
                        Text(
                          '星标可订阅',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: _groups.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final active = idx == groupIdx;
                        return Center(
                          child: ChoiceChip(
                            label: Text(_groups[idx].name),
                            selected: active,
                            onSelected: (_) =>
                                setModalState(() => groupIdx = idx),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                      itemCount: currentGroup.children.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 3.0,
                      ),
                      itemBuilder: (_, idx) {
                        final item = currentGroup.children[idx];
                        final selected =
                            _selectedCategory?.partitionId == item.partitionId;
                        final subscribed =
                            widget.controller.isPartitionSubscribed(item);
                        return Material(
                          color: selected
                              ? scheme.secondaryContainer
                              : scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              Navigator.pop(sheetContext);
                              _selectCategory(item, group: currentGroup);
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(left: 12, right: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected
                                            ? scheme.onSecondaryContainer
                                            : scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      subscribed
                                          ? Icons.star_rounded
                                          : Icons.star_outline_rounded,
                                      size: 18,
                                      color: subscribed
                                          ? scheme.primary
                                          : scheme.onSurfaceVariant,
                                    ),
                                    onPressed: () => widget.controller
                                        .togglePartitionSubscription(item),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BilibiliAuthButton extends StatelessWidget {
  const _BilibiliAuthButton({required this.controller});
  final DtvController controller;

  @override
  Widget build(BuildContext context) {
    final loggedIn = controller.bilibiliLoggedIn;
    return IconButton.filledTonal(
      tooltip: loggedIn ? '已登录 B站（点击退出）' : '登录 B站账号',
      onPressed: () async {
        if (loggedIn) {
          final confirm = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('退出 B站 登录？'),
              content: const Text('退出后部分高画质线路和弹幕用户名可能受限。'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('退出'),
                ),
              ],
            ),
          );
          if (confirm == true) {
            await controller.logoutBilibili();
          }
        } else {
          final ok = await controller.loginBilibili();
          if (context.mounted && ok) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('B站登录成功')),
            );
          }
        }
      },
      icon: Icon(
        loggedIn ? Icons.verified_user_rounded : Icons.login_rounded,
        size: 19,
      ),
    );
  }
}
