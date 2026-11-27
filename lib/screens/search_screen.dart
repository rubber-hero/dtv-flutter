import 'package:flutter/material.dart';
import '../models/dtv_models.dart';
import '../state/dtv_controller.dart';
import '../widgets/streamer_card.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.controller,
    required this.initialPlatform,
    required this.onOpenPlayer,
  });

  final DtvController controller;
  final PlatformType initialPlatform;
  final ValueChanged<Streamer> onOpenPlayer;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _input = TextEditingController();
  late PlatformType _platform;
  List<Streamer> _results = [];
  bool _searching = false;
  bool _hasSearched = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _platform = widget.initialPlatform;
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit([String? overrideQuery]) async {
    final keyword = (overrideQuery ?? _input.text).trim();
    if (keyword.isEmpty) return;
    if (overrideQuery != null) {
      _input.text = keyword;
    }
    widget.controller.addRecentSearch(keyword);
    FocusScope.of(context).unfocus();

    setState(() {
      _searching = true;
      _hasSearched = true;
      _error = null;
    });
    try {
      final list = await widget.controller.bridge.searchAnchors(
        _platform,
        keyword,
      );
      if (!mounted) return;
      setState(() {
        _results = list;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = '搜索失败：$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            controller: _input,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _submit(),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: _platform == PlatformType.douyin
                  ? '输入抖音直播间号（web_rid）'
                  : '搜索${_platform.label}主播、房间号或标题',
              isDense: true,
              filled: true,
              fillColor: isDark
                  ? Colors.white.withAlpha(18)
                  : Colors.black.withAlpha(11),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 11,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(99),
                borderSide: BorderSide.none,
              ),
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _input.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: () {
                        _input.clear();
                        setState(() {
                          _results = [];
                          _hasSearched = false;
                        });
                      },
                    ),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Platform filter segmented pills
          SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              scrollDirection: Axis.horizontal,
              itemCount: PlatformType.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final p = PlatformType.values[idx];
                final active = p == _platform;
                return ChoiceChip(
                  avatar: PlatformIcon(platform: p, size: 16),
                  label: Text(p.label),
                  selected: active,
                  showCheckmark: false,
                  selectedColor: p.accent,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : null,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                  onSelected: (_) {
                    setState(() => _platform = p);
                    if (_input.text.trim().isNotEmpty) {
                      _submit();
                    }
                  },
                );
              },
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (context, _) {
                if (_searching) {
                  return GridView.builder(
                    padding: const EdgeInsets.all(20),
                    itemCount: 6,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 18,
                      childAspectRatio: 1.04,
                    ),
                    itemBuilder: (_, __) => const StreamerCardSkeleton(),
                  );
                }

                if (!_hasSearched) {
                  final recent = widget.controller.recentSearches;
                  return ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      if (recent.isNotEmpty) ...[
                        Text(
                          '最近搜索',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: recent
                              .map(
                                (kw) => ActionChip(
                                  label: Text(kw),
                                  onPressed: () => _submit(kw),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: 24),
                      ],
                      Text(
                        _platform == PlatformType.douyin
                            ? '提示：抖音支持直接输入直播间 web_rid 精准直达。'
                            : '支持按主播昵称、直播间标题或房间号搜索，点击结果即可立即观看。',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  );
                }

                if (_error != null) {
                  return Center(child: Text(_error!));
                }

                if (_results.isEmpty) {
                  return const Center(child: Text('未找到匹配的主播或直播间'));
                }

                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  itemCount: _results.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 18,
                    childAspectRatio: 1.04,
                  ),
                  itemBuilder: (context, idx) {
                    final s = _results[idx];
                    return StreamerCard(
                      streamer: s,
                      showPlatformBadge: true,
                      followed: widget.controller.isFollowed(s),
                      onTap: () => widget.onOpenPlayer(s),
                      onLongPress: () => widget.controller.toggleFollow(s),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
