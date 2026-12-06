import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/content_service.dart';
import '../widgets/youth_list_group.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import '../widgets/youth_media.dart';
import 'content_detail_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key, this.onOpenDrawer});

  final VoidCallback? onOpenDrawer;

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final ContentService _service = ContentService();
  final TextEditingController _search = TextEditingController();

  String? _type;
  late Future<List<Map<String, dynamic>>> _future;

  static const _filters = <String?, String>{
    null: 'All',
    'news': 'News',
    'announcement': 'Announcements',
    'devotion': 'Devotions',
    'opportunity': 'Opportunities',
    'mission': 'Missions',
    'talent': 'Talent',
    'youth_business': 'Youth Businesses',
  };

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _load() {
    return _service.list(type: _type, query: _search.text);
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  void _applyFilter(String? type) {
    setState(() {
      _type = type;
      _future = _load();
    });
  }

  void _searchNow() {
    FocusScope.of(context).unfocus();
    setState(() => _future = _load());
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'Discover',
      subtitle: 'Youth news, devotions, opportunities and ministry stories.',
      leading: widget.onOpenDrawer == null
          ? null
          : IconButton(
              tooltip: 'Open menu',
              onPressed: widget.onOpenDrawer,
              icon: const Icon(Icons.menu_rounded),
            ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _search,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchNow(),
                      decoration: InputDecoration(
                        hintText: 'Search youth news, resources and opportunities',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: IconButton(
                          tooltip: _search.text.isEmpty ? 'Search' : 'Clear search',
                          onPressed: () {
                            if (_search.text.isEmpty) {
                              _searchNow();
                            } else {
                              _search.clear();
                              _searchNow();
                            }
                          },
                          icon: Icon(
                            _search.text.isEmpty
                                ? Icons.arrow_forward_rounded
                                : Icons.close_rounded,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final filter in _filters.entries) ...[
                            Builder(
                              builder: (context) {
                                final selected = _type == filter.key;
                                return ChoiceChip(
                                  label: Text(
                                    filter.value,
                                    style: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : AppColors.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  selected: selected,
                                  selectedColor: AppColors.primary,
                                  backgroundColor: AppColors.primaryLight,
                                  checkmarkColor: Colors.white,
                                  side: BorderSide(
                                    color: selected
                                        ? AppColors.primary
                                        : Colors.transparent,
                                  ),
                                  onSelected: (_) => _applyFilter(filter.key),
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    YouthSectionTitle(
                      _type == null
                          ? 'Latest resources'
                          : _filters[_type] ?? 'Resources',
                    ),
                  ],
                ),
              ),
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: YouthLoading(label: 'Loading resources…'),
                  );
                }

                if (snapshot.hasError) {
                  final message = snapshot.error is ApiException
                      ? (snapshot.error as ApiException).message
                      : 'Please check your connection and try again.';
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: YouthErrorState(message: message, onRetry: _refresh),
                  );
                }

                final items = snapshot.data ?? const <Map<String, dynamic>>[];
                if (items.isEmpty) {
                  return const SliverFillRemaining(
                    hasScrollBody: false,
                    child: YouthEmptyState(
                      icon: Icons.explore_outlined,
                      title: 'No matching resources',
                      message:
                          'New youth content and opportunities will appear here when available.',
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final id = _asInt(item['id']);
                      final type = '${item['type'] ?? 'resource'}';
                      final summary = _plainText('${item['summary'] ?? ''}');

                      return YouthGroupedItem(
                        index: index,
                        count: items.length,
                        child: YouthListRow(
                          icon: _iconForType(type),
                          imageUrl: MediaUrl.image(item),
                          title: '${item['title'] ?? 'Youth resource'}',
                          subtitle: summary.isEmpty ? _labelForType(type) : summary,
                          onTap: id == null
                              ? null
                              : () => _open(
                                    ContentDetailScreen(
                                      contentId: id,
                                      initialContent: item,
                                    ),
                                  ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '');
  }

  String _plainText(String value) {
    return value
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .trim();
  }

  String _labelForType(String type) {
    return switch (type) {
      'news' => 'News',
      'announcement' => 'Announcement',
      'devotion' => 'Devotion',
      'opportunity' => 'Opportunity',
      'mission' => 'Mission & Evangelism',
      'talent' => 'Talent Hub',
      'youth_business' => 'Youth Business',
      _ => 'Youth resource',
    };
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'news' => Icons.newspaper_outlined,
      'announcement' => Icons.campaign_outlined,
      'devotion' => Icons.menu_book_outlined,
      'opportunity' => Icons.work_outline,
      'mission' => Icons.public_outlined,
      'talent' => Icons.auto_awesome_outlined,
      'youth_business' => Icons.storefront_outlined,
      _ => Icons.article_outlined,
    };
  }
}
