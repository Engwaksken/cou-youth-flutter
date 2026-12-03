import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/account_service.dart';
import '../services/progress_service.dart';
import '../widgets/progress_report_view.dart';
import '../widgets/youth_list_group.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'youth_progress_detail_screen.dart';

/// Leader tools: follow the young people in your churches, and open the full
/// admin website for everything else.
class LeaderToolsScreen extends StatefulWidget {
  const LeaderToolsScreen({super.key, this.service});

  final ProgressService? service;

  @override
  State<LeaderToolsScreen> createState() => _LeaderToolsScreenState();
}

class _LeaderToolsScreenState extends State<LeaderToolsScreen> {
  late final ProgressService _service;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  YouthProgressPage? _page;
  final List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;

  int? _dioceseId;
  String _age = '';
  String _learning = '';

  AccountInfo get _account => AccountService.current.value ?? const AccountInfo();

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ProgressService();
    _scrollController.addListener(_onScroll);
    if (_account.canViewYouthProgress) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final page = await _fetch(1);
      if (!mounted) return;
      setState(() {
        _page = page;
        _items
          ..clear()
          ..addAll(page.items);
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Youth progress could not be loaded.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<YouthProgressPage> _fetch(int page) => _service.youth(
        query: _searchController.text,
        dioceseId: _dioceseId,
        age: _age,
        learning: _learning,
        page: page,
      );

  void _onScroll() {
    final page = _page;
    if (page == null || !page.hasMore || _loadingMore || _loading) return;
    if (_scrollController.position.extentAfter > 300) return;
    _loadMore(page.currentPage + 1);
  }

  Future<void> _loadMore(int next) async {
    setState(() => _loadingMore = true);
    try {
      final page = await _fetch(next);
      if (!mounted) return;
      setState(() {
        _page = page;
        _items.addAll(page.items);
      });
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), _load);
  }

  Future<void> _openAdminWebsite() async {
    final url = _account.adminUrl;
    if (url == null) return;
    await openExternalUrl(context, url);
  }

  Future<void> _chooseFilters() async {
    final page = _page;
    if (page == null) return;

    var dioceseId = _dioceseId;
    var age = _age;
    var learning = _learning;

    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Filter youth', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                if (page.dioceses.isNotEmpty) ...[
                  DropdownButtonFormField<int?>(
                    initialValue: dioceseId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Diocese'),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('All dioceses')),
                      for (final d in page.dioceses)
                        DropdownMenuItem<int?>(value: d['id'] as int?, child: Text('${d['name']}', overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (value) => setSheet(() => dioceseId = value),
                  ),
                  const SizedBox(height: 16),
                ],
                const Text('Age group', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(label: const Text('All'), selected: age.isEmpty, onSelected: (_) => setSheet(() => age = '')),
                    for (final entry in page.ageGroups.entries)
                      ChoiceChip(label: Text(entry.value), selected: age == entry.key, onSelected: (_) => setSheet(() => age = entry.key)),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('Courses', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(label: const Text('Any'), selected: learning.isEmpty, onSelected: (_) => setSheet(() => learning = '')),
                    for (final entry in page.learningFilters.entries)
                      ChoiceChip(label: Text(entry.value), selected: learning == entry.key, onSelected: (_) => setSheet(() => learning = entry.key)),
                  ],
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setSheet(() {
                          dioceseId = null;
                          age = '';
                          learning = '';
                        }),
                        child: const Text('Clear'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Apply'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (apply != true || !mounted) return;
    setState(() {
      _dioceseId = dioceseId;
      _age = age;
      _learning = learning;
    });
    await _load();
  }

  int get _activeFilters => (_dioceseId != null ? 1 : 0) + (_age.isNotEmpty ? 1 : 0) + (_learning.isNotEmpty ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final account = _account;

    return YouthScreenScaffold(
      title: 'Leader tools',
      subtitle: account.roles.isEmpty ? 'For leaders and administrators.' : account.roles.map((r) => r.display).join(', '),
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: RefreshIndicator(
        onRefresh: account.canViewYouthProgress ? _load : () async {},
        color: AppColors.primary,
        child: ListView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
          children: [
            if (account.adminUrl != null)
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.admin_panel_settings_outlined, color: AppColors.primary),
                  title: const Text('Open full admin', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Content, events, courses, approvals and settings on the website.'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18, color: AppColors.textMuted),
                  onTap: _openAdminWebsite,
                ),
              ),
            const SizedBox(height: 20),
            if (!account.canViewYouthProgress)
              const YouthEmptyState(
                icon: Icons.lock_outline_rounded,
                title: 'Youth progress isn\'t part of your role',
                message: 'Church and diocesan admins can follow youth progress here. Use the full admin for the parts of the platform you look after.',
              )
            else
              ..._progressSection(),
          ],
        ),
      ),
    );
  }

  List<Widget> _progressSection() {
    final page = _page;
    final stats = page?.stats ?? const <String, dynamic>{};

    return [
      const YouthSectionTitle('Youth progress', subtitle: 'Young people in your churches.'),
      if (page != null)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StatChip(label: 'Youth', value: stats['youth']),
            _StatChip(label: 'Taking courses', value: stats['enrolled']),
            _StatChip(label: 'Finished a course', value: stats['completed']),
            _StatChip(label: 'Certificates', value: stats['certificates']),
            _StatChip(label: 'Checked in this week', value: stats['active_week']),
          ],
        ),
      const SizedBox(height: 14),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              onSubmitted: (_) => _load(),
              decoration: const InputDecoration(
                hintText: 'Search by name or email',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: _activeFilters > 0,
            label: Text('$_activeFilters'),
            child: IconButton.filledTonal(
              tooltip: 'Filters',
              onPressed: page == null ? null : _chooseFilters,
              icon: const Icon(Icons.tune_rounded),
            ),
          ),
        ],
      ),
      const SizedBox(height: 14),
      if (_loading)
        const SizedBox(height: 240, child: YouthLoading(label: 'Loading youth…'))
      else if (_error != null)
        SizedBox(height: 300, child: YouthErrorState(message: _error!, onRetry: _load))
      else if (_items.isEmpty)
        const SizedBox(
          height: 260,
          child: YouthEmptyState(
            icon: Icons.groups_2_outlined,
            title: 'No youth found',
            message: 'Try a different search or clear the filters.',
          ),
        )
      else ...[
        Text('${page?.total ?? _items.length} young people', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
        const SizedBox(height: 8),
        for (final item in _items) ...[
          _YouthCard(
            item: item,
            onTap: () {
              final id = item['id'];
              if (id is! int) return;
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => YouthProgressDetailScreen(userId: id, name: '${item['name']}', service: _service),
              ));
            },
          ),
          const SizedBox(height: 10),
        ],
        if (_loadingMore) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
      ],
    ];
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({required this.label, required this.value});

  final String label;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: '${value ?? 0} ', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          TextSpan(text: label, style: const TextStyle(color: AppColors.textSecondary)),
        ]),
        style: const TextStyle(fontSize: 13),
      ),
    );
  }
}

class _YouthCard extends StatelessWidget {
  const _YouthCard({required this.item, required this.onTap});

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = '${item['name'] ?? ''}';
    final photo = '${item['photo_url'] ?? ''}';
    final profilePercent = item['profile_percent'] is int ? item['profile_percent'] as int : 0;
    final enrolled = item['courses_enrolled'] ?? 0;
    final completed = item['courses_completed'] ?? 0;
    final average = item['average_progress'] is int ? item['average_progress'] as int : 0;
    final church = [item['church'], item['diocese']].where((v) => v != null && '$v'.isNotEmpty).join(' · ');
    final lastActivity = DateTime.tryParse('${item['last_activity'] ?? ''}');

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: AppColors.primaryLight,
                    foregroundImage: photo.isEmpty ? null : NetworkImage(photo),
                    child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                        style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                        if (church.isNotEmpty)
                          Text(church, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                ],
              ),
              const SizedBox(height: 12),
              ProgressBar(percent: profilePercent, label: 'Profile complete'),
              const SizedBox(height: 6),
              Text(
                [
                  'Profile $profilePercent%',
                  'Courses $completed/$enrolled finished${enrolled is int && enrolled > 0 ? ' (avg $average%)' : ''}',
                  'Last active ${lastActivity == null ? 'never' : _ago(lastActivity)}',
                ].join(' · '),
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _ago(DateTime when) {
    final days = DateTime.now().difference(when.toLocal()).inDays;
    if (days <= 0) return 'today';
    if (days == 1) return 'yesterday';
    if (days < 30) return '$days days ago';
    final months = (days / 30).floor();
    return months == 1 ? 'a month ago' : '$months months ago';
  }
}
