/// A post's call-to-action button, e.g. "Apply now" for an opportunity.
///
/// The platform sends `action_link: {url, label}`; older servers send nothing.
class ContentAction {
  const ContentAction({required this.url, required this.label});

  final String url;
  final String label;

  /// Host shown under the button, e.g. "forms.gle".
  String get host {
    final h = Uri.tryParse(url)?.host ?? '';
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  static ContentAction? of(Map<String, dynamic> item) {
    final link = item['action_link'];
    final url = '${link is Map ? link['url'] ?? '' : item['action_url'] ?? ''}'
        .trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return null;
    }
    final label =
        '${link is Map ? link['label'] ?? '' : item['action_label'] ?? ''}'
            .trim();
    return ContentAction(
      url: url,
      label: label.isNotEmpty ? label : _defaultLabel('${item['type'] ?? ''}'),
    );
  }

  static String _defaultLabel(String type) => switch (type) {
    'opportunity' ||
    'scholarship' ||
    'career' ||
    'skills' ||
    'entrepreneurship' => 'Apply now',
    'volunteering' ||
    'mission' ||
    'community_transformation' ||
    'advocacy' => 'Sign up',
    _ => 'Learn more',
  };
}
