import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/progress_service.dart';
import '../widgets/progress_report_view.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

/// A leader's view of one young person's progress.
class YouthProgressDetailScreen extends StatefulWidget {
  const YouthProgressDetailScreen({
    super.key,
    required this.userId,
    required this.name,
    this.service,
  });

  final int userId;
  final String name;
  final ProgressService? service;

  @override
  State<YouthProgressDetailScreen> createState() => _YouthProgressDetailScreenState();
}

class _YouthProgressDetailScreenState extends State<YouthProgressDetailScreen> {
  late final ProgressService _service;
  late Future<Map<String, dynamic>> _future;

  static const _ageGroups = {'teen': 'Teen', 'youth': 'Youth', 'young_adult': 'Young adult'};

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ProgressService();
    _future = _service.youthDetail(widget.userId);
  }

  Future<void> _refresh() async {
    setState(() => _future = _service.youthDetail(widget.userId));
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: widget.name,
      subtitle: 'Progress',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const YouthLoading(label: 'Loading progress…');
            }

            if (snapshot.hasError) {
              final message = snapshot.error is ApiException
                  ? (snapshot.error as ApiException).message
                  : 'This progress report could not be loaded.';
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

            final report = snapshot.data ?? const <String, dynamic>{};
            final member = report['member'] is Map ? Map<String, dynamic>.from(report['member'] as Map) : <String, dynamic>{};
            final joined = DateTime.tryParse('${member['joined_at'] ?? ''}');
            final details = [
              _ageGroups['${member['age_group']}'],
              member['church'],
              member['diocese'],
              if (joined != null) 'joined ${joined.day}/${joined.month}/${joined.year}',
            ].where((v) => v != null && '$v'.isNotEmpty).join(' · ');

            return ProgressReportView(
              report: report,
              header: details.isEmpty
                  ? null
                  : Text(details, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            );
          },
        ),
      ),
    );
  }
}
