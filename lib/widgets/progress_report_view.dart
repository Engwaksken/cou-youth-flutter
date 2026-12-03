import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import 'youth_list_group.dart';

/// The body of a progress report: profile, courses, academy and involvement.
///
/// Shown to members on "My Progress" (with next steps) and to leaders when they
/// open a young person's progress.
class ProgressReportView extends StatelessWidget {
  const ProgressReportView({
    super.key,
    required this.report,
    this.header,
    this.onNextStep,
    this.onOpenCourse,
  });

  final Map<String, dynamic> report;

  /// Shown above everything else, e.g. the member's name for leaders.
  final Widget? header;

  /// Called with a next step's `target`, e.g. {screen: course, id: 4}.
  final void Function(Map<String, dynamic> target)? onNextStep;

  final void Function(int courseId, String title)? onOpenCourse;

  @override
  Widget build(BuildContext context) {
    final profile = _map(report['profile']);
    final totals = _map(report['totals']);
    final engagement = _map(report['engagement']);
    final courses = _list(report['courses']);
    final academy = _list(report['academy']);
    final steps = _list(report['next_steps']);
    final certificates = _int(totals['certificates']) + _int(totals['academy_certified']);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        if (header != null) ...[header!, const SizedBox(height: 16)],
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 2.3,
          children: [
            _StatTile(value: '${_int(profile['percent'])}%', label: 'Profile complete', icon: Icons.person_outline),
            _StatTile(value: '${_int(totals['completed'])}/${_int(totals['enrolled'])}', label: 'Courses finished', icon: Icons.menu_book_outlined),
            _StatTile(value: '${_int(totals['lessons_done'])}', label: 'Lessons done', icon: Icons.checklist_rounded),
            _StatTile(value: '$certificates', label: certificates == 1 ? 'Certificate' : 'Certificates', icon: Icons.workspace_premium_outlined),
          ],
        ),
        if (steps.isNotEmpty) ...[
          const SizedBox(height: 22),
          const YouthSectionTitle('Next steps'),
          YouthListGroup(
            children: [
              for (final step in steps)
                YouthListRow(
                  icon: _stepIcon('${step['icon']}'),
                  title: '${step['text'] ?? ''}',
                  subtitleMaxLines: 2,
                  onTap: onNextStep == null ? null : () => onNextStep!(_map(step['target'])),
                ),
            ],
          ),
        ],
        const SizedBox(height: 22),
        const YouthSectionTitle('Profile'),
        _ProfileCard(profile: profile),
        const SizedBox(height: 22),
        const YouthSectionTitle('Courses'),
        if (courses.isEmpty)
          const _EmptyCard(text: 'No courses yet. Lessons, quiz results and certificates show up here once a course is started.')
        else
          for (final course in courses) ...[
            _CourseCard(
              course: course,
              onTap: onOpenCourse != null && course['course_id'] is int
                  ? () => onOpenCourse!(course['course_id'] as int, '${course['title']}')
                  : null,
            ),
            const SizedBox(height: 10),
          ],
        if (academy.isNotEmpty) ...[
          const SizedBox(height: 12),
          const YouthSectionTitle('Leadership academy'),
          for (final track in academy) ...[
            _TrackCard(track: track),
            const SizedBox(height: 10),
          ],
        ],
        const SizedBox(height: 12),
        const YouthSectionTitle('Involvement'),
        YouthListGroup(
          children: [
            YouthListRow(
              icon: Icons.local_fire_department_outlined,
              title: '${_int(engagement['streak_current'])}-day check-in streak',
              subtitle: 'Best ${_int(engagement['streak_best'])} · ${_int(engagement['checkins_30'])} check-ins in 30 days',
            ),
            YouthListRow(
              icon: Icons.event_available_outlined,
              title: 'Events attended: ${_int(engagement['events_attended'])} of ${_int(engagement['events_registered'])}',
            ),
            YouthListRow(
              icon: Icons.groups_2_outlined,
              title: 'Life groups: ${_int(engagement['groups'])}',
              subtitle: '${_int(engagement['group_meetings'])} meetings attended',
            ),
            YouthListRow(
              icon: Icons.handshake_outlined,
              title: 'Mentoring check-ins: ${_int(engagement['mentor_checkins'])}',
            ),
            YouthListRow(
              icon: Icons.public_outlined,
              title: 'Mission teams: ${_int(engagement['missions'])}',
            ),
          ],
        ),
      ],
    );
  }

  static IconData _stepIcon(String icon) => switch (icon) {
        'fa-user-pen' => Icons.edit_outlined,
        'fa-book-open' => Icons.menu_book_outlined,
        'fa-circle-question' => Icons.quiz_outlined,
        'fa-award' => Icons.workspace_premium_outlined,
        'fa-people-group' => Icons.groups_2_outlined,
        'fa-fire' => Icons.local_fire_department_outlined,
        _ => Icons.arrow_forward_rounded,
      };
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.value, required this.label, required this.icon});

  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile});

  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final percent = _int(profile['percent']);
    final checks = _list(profile['checks']);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProgressBar(percent: percent, label: 'Profile complete'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final check in checks)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      check['done'] == true ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 18,
                      color: check['done'] == true ? AppColors.success : AppColors.textMuted,
                    ),
                    label: Text('${check['label']}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, this.onTap});

  final Map<String, dynamic> course;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final status = '${course['status']}';
    final quizzesTotal = _int(course['quizzes_total']);
    final best = course['best_score'];
    final (statusLabel, statusColor) = switch (status) {
      'completed' => ('Finished', AppColors.success),
      'in_progress' => ('In progress', AppColors.warning),
      _ => ('Not started', AppColors.textMuted),
    };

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
                  Expanded(
                    child: Text(
                      '${course['title']}',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                  ),
                  Text(statusLabel, style: TextStyle(color: statusColor, fontWeight: FontWeight.w700, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 10),
              ProgressBar(percent: _int(course['percent']), label: 'Course progress'),
              const SizedBox(height: 8),
              Text(
                [
                  'Lessons ${_int(course['lessons_done'])}/${_int(course['lessons_total'])}',
                  if (quizzesTotal > 0) 'Quizzes ${_int(course['quizzes_passed'])}/$quizzesTotal passed${best is int ? ' (best $best%)' : ''}',
                  if (course['certificate_number'] != null) 'Certificate ${course['certificate_number']}',
                ].join(' · '),
                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track});

  final Map<String, dynamic> track;

  @override
  Widget build(BuildContext context) {
    final done = _int(track['done']);
    final total = _int(track['total']);
    final status = track['certification_status'];
    final statusText = switch (status) {
      'certified' => 'Certified',
      'awaiting_signoff' => 'Awaiting sign-off',
      'declined' => 'Not yet approved',
      _ => track['complete'] == true ? 'Ready to request certificate' : null,
    };

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${track['title']}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text('${track['level']} · $done of $total courses done', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            ProgressBar(percent: total == 0 ? 0 : (done * 100 / total).round(), label: 'Track progress'),
            if (statusText != null) ...[
              const SizedBox(height: 8),
              Text(statusText, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: status == 'certified' ? AppColors.success : AppColors.warning)),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: const TextStyle(color: AppColors.textSecondary)),
      ),
    );
  }
}

/// A labelled percentage bar.
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.percent, required this.label});

  final int percent;
  final String label;

  @override
  Widget build(BuildContext context) {
    final value = percent.clamp(0, 100);

    return Semantics(
      label: label,
      value: '$value%',
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: value / 100,
                minHeight: 8,
                backgroundColor: AppColors.primaryLight,
                color: value >= 100 ? AppColors.success : AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          ExcludeSemantics(
            child: Text('$value%', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          ),
        ],
      ),
    );
  }
}

Map<String, dynamic> _map(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> _list(dynamic value) => value is List
    ? value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList()
    : <Map<String, dynamic>>[];

int _int(dynamic value) => value is int ? value : (value is num ? value.round() : int.tryParse('$value') ?? 0);
