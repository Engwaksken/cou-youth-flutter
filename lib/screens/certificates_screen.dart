import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/certificate_service.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

/// My Certificates: certificates from finished courses and attended events.
class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key, this.service, this.openUrl});

  final CertificateService? service;

  /// Opens a certificate link; defaults to the system browser (replaced in tests).
  final Future<void> Function(BuildContext context, String url)? openUrl;

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

enum _Filter { all, courses, events }

class _CertificatesScreenState extends State<CertificatesScreen> {
  late final CertificateService _service;
  late Future<List<MemberCertificate>> _future;
  _Filter _filter = _Filter.all;
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CertificateService();
    _future = _service.list();
  }

  Future<void> _refresh() async {
    setState(() => _future = _service.list());
    await _future;
  }

  Future<void> _open(MemberCertificate certificate, {required bool pdf}) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final links = await _service.links(certificate);
      if (!mounted) return;
      final open = widget.openUrl ?? openExternalUrl;
      await open(context, pdf ? links.pdfUrl : links.viewUrl);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  void _showCertificate(MemberCertificate certificate) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _KindIcon(kind: certificate.kind),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            certificate.title,
                            style: Theme.of(sheetContext).textTheme.titleLarge
                                ?.copyWith(
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            certificate.label,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (certificate.details != null)
                  _DetailRow(label: 'Event', value: certificate.details!),
                _DetailRow(
                  label: 'Certificate number',
                  value: certificate.number.isEmpty ? '—' : certificate.number,
                ),
                _DetailRow(
                  label: 'Issued',
                  value: certificate.issuedAt == null
                      ? '—'
                      : formatCertificateDate(certificate.issuedAt!),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _open(certificate, pdf: false);
                        },
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('View'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          _open(certificate, pdf: true);
                        },
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Download PDF'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Opens in your browser, where you can also print or share it.',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'My Certificates',
      subtitle: 'Certificates from completed courses and events you attended.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: FutureBuilder<List<MemberCertificate>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const YouthLoading(label: 'Loading certificates…');
            }

            if (snapshot.hasError) {
              final message = snapshot.error is ApiException
                  ? (snapshot.error as ApiException).message
                  : 'Certificates could not be loaded.';
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * .55,
                    child: YouthErrorState(message: message, onRetry: _refresh),
                  ),
                ],
              );
            }

            final all = snapshot.data ?? const <MemberCertificate>[];
            if (all.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(
                    height: 420,
                    child: YouthEmptyState(
                      icon: Icons.workspace_premium_outlined,
                      title: 'No certificates yet',
                      message:
                          'Finish a course, or attend an event that gives certificates, and it will appear here.',
                    ),
                  ),
                ],
              );
            }

            final courses = all.where((c) => !c.isEvent).length;
            final events = all.length - courses;
            final items = switch (_filter) {
              _Filter.all => all,
              _Filter.courses => all.where((c) => !c.isEvent).toList(),
              _Filter.events => all.where((c) => c.isEvent).toList(),
            };

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                if (_opening) const LinearProgressIndicator(minHeight: 2),
                Wrap(
                  spacing: 8,
                  children: [
                    _chip('All (${all.length})', _Filter.all),
                    _chip('Courses ($courses)', _Filter.courses),
                    _chip('Events ($events)', _Filter.events),
                  ],
                ),
                const SizedBox(height: 12),
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Text(
                      _filter == _Filter.events
                          ? 'No event certificates yet.'
                          : 'No course certificates yet.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                for (final certificate in items) ...[
                  _CertificateCard(
                    certificate: certificate,
                    onTap: () => _showCertificate(certificate),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chip(String label, _Filter filter) {
    return ChoiceChip(
      label: Text(label),
      selected: _filter == filter,
      onSelected: (_) => setState(() => _filter = filter),
    );
  }
}

class _CertificateCard extends StatelessWidget {
  const _CertificateCard({required this.certificate, required this.onTap});

  final MemberCertificate certificate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final subtitle = [
      certificate.label,
      if (certificate.issuedAt != null)
        formatCertificateDate(certificate.issuedAt!),
    ].join(' · ');

    return Card(
      child: ListTile(
        minVerticalPadding: 14,
        leading: _KindIcon(kind: certificate.kind),
        title: Text(
          certificate.title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            subtitle,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textMuted,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _KindIcon extends StatelessWidget {
  const _KindIcon({required this.kind});

  final CertificateKind kind;

  @override
  Widget build(BuildContext context) {
    final isEvent = kind == CertificateKind.event;
    return Container(
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Icon(
        isEvent
            ? Icons.event_available_outlined
            : Icons.workspace_premium_outlined,
        color: AppColors.primary,
        semanticLabel: isEvent ? 'Event certificate' : 'Course certificate',
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

const _months = [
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

/// "4 Dec 2026".
String formatCertificateDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';
