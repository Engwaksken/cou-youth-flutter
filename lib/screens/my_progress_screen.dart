import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/progress_service.dart';
import '../widgets/progress_report_view.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'certificates_screen.dart';
import 'course_detail_screen.dart';
import 'courses_screen.dart';
import 'edit_profile_screen.dart';
import 'life_groups_screen.dart';

/// The member's own progress: profile, courses, academy, involvement and next steps.
class MyProgressScreen extends StatefulWidget {
  const MyProgressScreen({super.key, this.service});

  final ProgressService? service;

  @override
  State<MyProgressScreen> createState() => _MyProgressScreenState();
}

class _MyProgressScreenState extends State<MyProgressScreen> {
  late final ProgressService _service;
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? ProgressService();
    _future = _service.mine();
  }

  Future<void> _refresh() async {
    setState(() => _future = _service.mine());
    await _future;
  }

  Future<void> _push(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) await _refresh();
  }

  void _openStep(Map<String, dynamic> target) {
    switch ('${target['screen']}') {
      case 'profile':
        _push(const EditProfileScreen());
      case 'course':
        final id = target['id'];
        if (id is int) _push(CourseDetailScreen(courseId: id));
      case 'courses':
        _push(CoursesScreen(onBack: () => Navigator.of(context).maybePop()));
      case 'certificates':
        _push(const CertificatesScreen());
      case 'life_groups':
        _push(const LifeGroupsScreen());
      default:
        Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'My Progress',
      subtitle: 'Your profile, courses and involvement in one place.',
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
              return const YouthLoading(label: 'Loading your progress…');
            }

            if (snapshot.hasError) {
              final message = snapshot.error is ApiException
                  ? (snapshot.error as ApiException).message
                  : 'Your progress could not be loaded.';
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

            return ProgressReportView(
              report: snapshot.data ?? const {},
              header: const Text(
                'Leaders in your church can see this too, so they can cheer you on and help where you\'re stuck.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
              onNextStep: _openStep,
              onOpenCourse: (id, _) => _push(CourseDetailScreen(courseId: id)),
            );
          },
        ),
      ),
    );
  }
}
