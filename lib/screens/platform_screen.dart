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
        // Prefer first subscribed partition if available.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final ctrl = widget.controller;
        final hasSub = ctrl.subscribedForPlatform(widget.platform).isNotEmpty;
        final simpleMode = ctrl.isSimpleMode(widget.platform);
        final stripItems = _quickStripItems(simpleMode);

        return RefreshIndicator(
          onRefresh: () => _loadRooms(reset: true),
          edgeOffset: 16,
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              // Clean platform header + search capsule
              SliverToBoxAdapter(
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
                    child: Row(
                      children: [
                        PlatformIcon(platform: widget.platform, size: 26),
                        const SizedBox(width: 9),
                        Text(
                          widget.platform.label,
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: GestureDetector(
                            onTap: widget.onOpenSearch,
                            child: Container(
                              height: 40,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? Colors.white.withAlpha(18)
                                    : Colors.black.withAlpha(11),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    size: 18,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withAlpha(135),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '搜索${widget.platform.label}主播或房间',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (widget.platform == PlatformType.bilibili) ...[
                          const SizedBox(width: 8),
                          _BilibiliAuthButton(controller: ctrl),
                        ],
                        const SizedBox(width: 6),
                        Tooltip(
                          message: hasSub
                              ? (simpleMode ? '退出简易模式' : '简易模式（仅看已订阅分区）')
                              : '先订阅分区后可开启简易模式',
                          child: IconButton(
                            onPressed: hasSub
                                ? () => ctrl.toggleSimpleMode(widget.platform)
                                : null,
                            icon: Icon(
                              Icons.grid_view_rounded,
                              size: 21,
                              color: !hasSub
                                  ? Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withAlpha(65)
                                  : simpleMode
                                      ? widget.platform.accent
                                      : null,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Partition pill strip + All categories button
              if (!_loadingCategories && stripItems.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 46,
                    child: Row(
                      children: [
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.only(left: 20, right: 8),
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
                                  onTap: () => _selectCategory(item),
                                  onLongPress: () =>
                                      ctrl.togglePartitionSubscription(item),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? widget.platform.accent
                                          : (isDark
                                              ? Colors.white.withAlpha(16)
                                              : Colors.black.withAlpha(10)),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (subscribed) ...[
                                          Icon(
                                            Icons.star_rounded,
                                            size: 13,
                                            color: selected
                                                ? Colors.white
                                                : widget.platform.accent,
                                          ),
                                          const SizedBox(width: 4),
                                        ],
                                        Text(
                                          item.name,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: selected
                                                ? Colors.white
                                                : Theme.of(context)
                                                    .colorScheme
                                                    .onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        if (!simpleMode)
                          Padding(
                            padding: const EdgeInsets.only(right: 16, left: 4),
                            child: Material(
                              color: isDark
                                  ? Colors.white.withAlpha(18)
                                  : Colors.black.withAlpha(11),
                              borderRadius: BorderRadius.circular(99),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => _openCategorySheet(context),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.tune_rounded, size: 16),
                                      SizedBox(width: 4),
                                      Text(
                                        '分区',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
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
                  ),
                ),

              // Douyu 3rd-level sub-category chips
              if (widget.platform == PlatformType.douyu &&
                  _douyuCate3List.isNotEmpty)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 38,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                      scrollDirection: Axis.horizontal,
                      itemCount: _douyuCate3List.length + 1,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final isAll = index == 0;
                        final c3 = isAll ? null : _douyuCate3List[index - 1];
                        final active = isAll
                            ? _selectedDouyuCate3 == null
                            : _selectedDouyuCate3?.id == c3?.id;
                        return GestureDetector(
                          onTap: () {
                            setState(() => _selectedDouyuCate3 = c3);
                            _loadRooms(reset: true);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? widget.platform.accent.withAlpha(32)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(
                                color: active
                                    ? widget.platform.accent
                                    : (isDark
                                        ? Colors.white.withAlpha(24)
                                        : Colors.black.withAlpha(18)),
                              ),
                            ),
                            child: Text(
                              isAll ? '全部' : c3!.name,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight:
                                    active ? FontWeight.w700 : FontWeight.w500,
                                color: active ? widget.platform.accent : null,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 12)),

              // Content Grid / Skeleton / Error
              if (_loadingCategories || _loadingRooms)
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    delegate: SliverChildBuilderDelegate(
                      (_, __) => const StreamerCardSkeleton(),
                      childCount: 8,
                    ),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 18,
                      childAspectRatio: 1.04,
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
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withAlpha(110),
                          ),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () => _loadRooms(reset: true),
                            child: const Text('重新加载'),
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
                                    behavior: SnackBarBehavior.floating,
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
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 18,
                          childAspectRatio: 1.04,
                        ),
                      );
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 18, 0, 114),
                    child: Center(
                      child: _loadingMore
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            )
                          : Text(
                              _hasMore ? '上拉加载更多' : '已经到底啦',
                              style: Theme.of(context).textTheme.bodySmall,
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
        : _groups.indexWhere((g) => g.id == _selectedGroup!.id).clamp(0, _groups.length - 1);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setModalState) {
          final currentGroup = _groups[groupIdx];
          final isDark = Theme.of(context).brightness == Brightness.dark;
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
                          '点星标可订阅为快捷入口',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      scrollDirection: Axis.horizontal,
                      itemCount: _groups.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final active = idx == groupIdx;
                        return ChoiceChip(
                          label: Text(_groups[idx].name),
                          selected: active,
                          onSelected: (_) => setModalState(() => groupIdx = idx),
                          showCheckmark: false,
                          selectedColor: widget.platform.accent,
                          labelStyle: TextStyle(
                            color: active ? Colors.white : null,
                            fontWeight:
                                active ? FontWeight.w700 : FontWeight.w500,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(99),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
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
                        childAspectRatio: 3.1,
                      ),
                      itemBuilder: (_, idx) {
                        final item = currentGroup.children[idx];
                        final selected =
                            _selectedCategory?.partitionId == item.partitionId;
                        final subscribed =
                            widget.controller.isPartitionSubscribed(item);
                        return Material(
                          color: selected
                              ? widget.platform.accent.withAlpha(32)
                              : (isDark
                                  ? Colors.white.withAlpha(14)
                                  : Colors.black.withAlpha(9)),
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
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
                                            ? widget.platform.accent
                                            : null,
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      subscribed
                                          ? Icons.star_rounded
                                          : Icons.star_border_rounded,
                                      size: 18,
                                      color: subscribed
                                          ? widget.platform.accent
                                          : Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withAlpha(110),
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
    return Tooltip(
      message: loggedIn ? '已登录 B站（点击退出）' : '登录 B站账号解锁高画质与弹幕',
      child: Material(
        color: loggedIn
            ? Colors.green.withAlpha(28)
            : PlatformType.bilibili.accent.withAlpha(28),
        borderRadius: BorderRadius.circular(99),
        child: InkWell(
          borderRadius: BorderRadius.circular(99),
          onTap: () async {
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
                  const SnackBar(
                    content: Text('B站登录成功'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  loggedIn
                      ? Icons.verified_user_rounded
                      : Icons.login_rounded,
                  size: 15,
                  color: loggedIn ? Colors.green : PlatformType.bilibili.accent,
                ),
                const SizedBox(width: 4),
                Text(
                  loggedIn ? '已登录' : '登录',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color:
                        loggedIn ? Colors.green : PlatformType.bilibili.accent,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
