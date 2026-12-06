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
      final open = widget.openUrl ?? (pdf ? openExternalUrl : openInAppBrowser);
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
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CertificatePreview(certificate: certificate),
                    const SizedBox(height: 18),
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
                    const SizedBox(height: 10),
                    const Text(
                      'View shows the full certificate, ready to print or share.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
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

/// A small, centred certificate: double frame, heading, title and details,
/// like the printed one.
class _CertificatePreview extends StatelessWidget {
  const _CertificatePreview({required this.certificate});

  final MemberCertificate certificate;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFC9A227);
    final theme = Theme.of(context).textTheme;
    // "Certificate of attendance" -> "Certificate of Attendance".
    final words = certificate.label.split(' ').where((w) => w.isNotEmpty);
    final heading = [
      for (final (i, w) in words.indexed)
        i == 0 || w.length > 2 ? '${w[0].toUpperCase()}${w.substring(1)}' : w,
    ].join(' ');

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.primary, width: 3),
        borderRadius: BorderRadius.circular(6),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22101828),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
        decoration: BoxDecoration(
          border: Border.all(color: gold, width: 1),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              certificate.isEvent
                  ? Icons.event_available_outlined
                  : Icons.workspace_premium_outlined,
              color: gold,
              size: 34,
              semanticLabel: certificate.isEvent
                  ? 'Event certificate'
                  : 'Course certificate',
            ),
            const SizedBox(height: 8),
            Text(
              'CHURCH OF UGANDA YOUTH',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.primary,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 2.4,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              heading,
              textAlign: TextAlign.center,
              style: theme.titleLarge?.copyWith(
                color: AppColors.primary,
                fontFamily: 'serif',
                fontWeight: FontWeight.w500,
              ),
            ),
            Container(
              width: 90,
              height: 1.5,
              margin: const EdgeInsets.symmetric(vertical: 10),
              color: gold,
            ),
            Text(
              certificate.isEvent ? 'for attending' : 'for completing',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              certificate.title,
              textAlign: TextAlign.center,
              style: theme.titleMedium?.copyWith(
                color: AppColors.textPrimary,
                fontFamily: 'serif',
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
            if (certificate.details != null) ...[
              const SizedBox(height: 6),
              Text(
                certificate.details!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _Stamp(
                    label: 'Issued',
                    value: certificate.issuedAt == null
                        ? '—'
                        : formatCertificateDate(certificate.issuedAt!),
                  ),
                ),
                Container(width: 1, height: 30, color: AppColors.border),
                Expanded(
                  child: _Stamp(
                    label: 'Certificate No.',
                    value: certificate.number.isEmpty
                        ? '—'
                        : certificate.number,
                    mono: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp({required this.label, required this.value, this.mono = false});

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            color: AppColors.textMuted,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFamily: mono ? 'monospace' : null,
          ),
        ),
      ],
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
