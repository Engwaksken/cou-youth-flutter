import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/content_service.dart';
import '../core/utils/external_links.dart';
import '../models/content_action.dart';
import '../widgets/youth_media.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

class ContentDetailScreen extends StatefulWidget {
  const ContentDetailScreen({
    super.key,
    required this.contentId,
    this.initialContent,
  });

  final int contentId;
  final Map<String, dynamic>? initialContent;

  @override
  State<ContentDetailScreen> createState() => _ContentDetailScreenState();
}

class _ContentDetailScreenState extends State<ContentDetailScreen> {
  final ContentService _service = ContentService();
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.show(widget.contentId);
  }

  void _retry() {
    setState(() => _future = _service.show(widget.contentId));
  }

  @override
  Widget build(BuildContext context) {
    final initialType = '${widget.initialContent?['type'] ?? 'Resource'}'
        .replaceAll('_', ' ');

    return YouthScreenScaffold(
      title: initialType,
      subtitle: 'Youth news, resources and ministry information.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        initialData: widget.initialContent,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              snapshot.data == null) {
            return const YouthLoading(label: 'Loading resource…');
          }

          if (snapshot.hasError && snapshot.data == null) {
            final message = snapshot.error is ApiException
                ? (snapshot.error as ApiException).message
                : 'This resource could not be loaded.';
            return YouthErrorState(message: message, onRetry: _retry);
          }

          final item = snapshot.data ?? widget.initialContent ?? const {};
          final title = '${item['title'] ?? 'Youth resource'}';
          final summary = _plainText('${item['summary'] ?? ''}');
          final body = _plainText('${item['body'] ?? item['content'] ?? ''}');
          final type = '${item['type'] ?? 'resource'}'.replaceAll('_', ' ');
          final published = item['published_at'] ?? item['created_at'];
          final hasMedia =
              MediaUrl.image(item) != null ||
              MediaUrl.video(item) != null ||
              MediaUrl.externalVideo(item) != null;
          final action = ContentAction.of(item);
          final externalLink = MediaUrl.externalVideo(item) == null
              ? MediaUrl.resolve(item['external_url'])
              : null;
          final link = externalLink == action?.url ? null : externalLink;
          final file = MediaUrl.resolve(item['file_url'] ?? item['file_path']);

          return SelectionArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              children: [
                if (hasMedia) ...[
                  ContentMediaView(item: item),
                  const SizedBox(height: 14),
                ],
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _iconForType('${item['type'] ?? 'resource'}'),
                            color: AppColors.primary,
                            size: 27,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(label: Text(type)),
                            if (published != null)
                              Chip(
                                avatar: const Icon(
                                  Icons.calendar_today_outlined,
                                  size: 16,
                                ),
                                label: Text(_formatDate('$published')),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                              ),
                        ),
                        if (summary.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          Text(
                            summary,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(
                                  color: AppColors.textSecondary,
                                  height: 1.5,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                        if (action != null) ...[
                          const SizedBox(height: 18),
                          _ActionButton(action: action),
                        ],
                        const SizedBox(height: 20),
                        const Divider(),
                        const SizedBox(height: 18),
                        Text(
                          body.isEmpty
                              ? 'No additional details are available.'
                              : body,
                          style: Theme.of(context).textTheme.bodyLarge
                              ?.copyWith(
                                color: AppColors.textPrimary,
                                height: 1.65,
                              ),
                        ),
                        if (action != null) ...[
                          const SizedBox(height: 22),
                          _ActionCard(action: action),
                        ],
                        if (link != null || file != null) ...[
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (link != null)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      openExternalUrl(context, link),
                                  icon: const Icon(Icons.open_in_new_rounded),
                                  label: const Text('Open link'),
                                ),
                              if (file != null)
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      openExternalUrl(context, file),
                                  icon: const Icon(Icons.attach_file_rounded),
                                  label: const Text('Open attachment'),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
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

  String _plainText(String value) {
    return value
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

/// The post's main button ("Apply now", "Register"…), full width.
class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.action});
  final ContentAction action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          onPressed: () => openExternalUrl(context, action.url),
          icon: const Icon(Icons.open_in_new_rounded),
          label: Text(action.label),
        ),
        if (action.host.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Opens ${action.host}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
        ],
      ],
    );
  }
}

/// The same button again after the text, in a highlighted box.
class _ActionCard extends StatelessWidget {
  const _ActionCard({required this.action});
  final ContentAction action;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryFaint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: .22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ready to take the next step?',
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 12),
          _ActionButton(action: action),
        ],
      ),
    );
  }
}
