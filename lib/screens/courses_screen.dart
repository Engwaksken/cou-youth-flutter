import 'package:flutter/material.dart';

import '../core/api/api_config.dart';
import '../core/localization/module_strings.dart';
import '../core/theme/app_colors.dart';
import '../services/course_service.dart';
import '../widgets/youth_media.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'course_detail_screen.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({
    super.key,
    this.onOpenDrawer,
    this.onBack,
    this.myLearningOnly = false,
  });

  final VoidCallback? onOpenDrawer;
  final VoidCallback? onBack;

  /// Show only the courses the youth is enrolled in, with their progress.
  final bool myLearningOnly;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late final CourseService _service;
  late Future<List<Map<String, dynamic>>> _courses;

  bool get _signedIn => (ApiConfig.client.authToken ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _service = CourseService(ApiConfig.client);
    _courses = _load();
  }

  Future<List<Map<String, dynamic>>> _load() =>
      _service.list(enrolledOnly: widget.myLearningOnly && _signedIn);

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _courses = future);
    await future;
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _openCourse(Map<String, dynamic> course) async {
    final id = CourseJson.asInt(course['id']);
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This course cannot be opened right now.'),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseDetailScreen(courseId: id, initialCourse: course),
      ),
    );
    // Enrolment and progress may have changed.
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.myLearningOnly
        ? 'My Learning'
        : ModuleStrings.text(context, 'courses');

    return YouthScreenScaffold(
      title: title,
      subtitle: widget.myLearningOnly
          ? 'Pick up where you left off and track your progress.'
          : 'Grow in faith through youth discipleship and learning.',
      leading: IconButton(
        tooltip: widget.onBack != null ? 'Back to Home' : 'Back',
        onPressed: _handleBack,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      actions: widget.onOpenDrawer == null
          ? null
          : [
              IconButton(
                tooltip: 'Open menu',
                onPressed: widget.onOpenDrawer,
                icon: const Icon(Icons.menu_rounded),
              ),
            ],
      child: RefreshIndicator(
        onRefresh: _refresh,
        color: AppColors.primary,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _courses,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const YouthLoading(label: 'Loading courses…');
            }

            if (snapshot.hasError) {
              return _scrollable(
                YouthErrorState(
                  title: ModuleStrings.text(context, 'courses_load_failed'),
                  onRetry: _refresh,
                ),
              );
            }

            final courses = snapshot.data ?? const <Map<String, dynamic>>[];
            if (courses.isEmpty) {
              return _scrollable(
                YouthEmptyState(
                  icon: Icons.menu_book_outlined,
                  title: widget.myLearningOnly
                      ? 'You have not enrolled in a course yet'
                      : ModuleStrings.text(context, 'no_courses'),
                  message: widget.myLearningOnly
                      ? 'Open Courses, pick one and tap Enrol to start learning.'
                      : 'Published discipleship courses will appear here.',
                ),
              );
            }

            // Courses the youth is in come first, then the rest.
            final enrolled = courses.where(CourseJson.isEnrolled).toList();
            final others = courses
                .where((c) => !CourseJson.isEnrolled(c))
                .toList();

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              children: [
                if (enrolled.isNotEmpty && !widget.myLearningOnly) ...[
                  const _SectionHeading('My learning'),
                  const SizedBox(height: 8),
                ],
                for (final course in enrolled) ...[
                  _CourseCard(course: course, onTap: () => _openCourse(course)),
                  const SizedBox(height: 12),
                ],
                if (others.isNotEmpty && enrolled.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const _SectionHeading('More courses'),
                  const SizedBox(height: 8),
                ],
                for (final course in others) ...[
                  _CourseCard(course: course, onTap: () => _openCourse(course)),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _scrollable(Widget child) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      SizedBox(height: MediaQuery.sizeOf(context).height * .55, child: child),
    ],
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: Theme.of(context).textTheme.titleMedium?.copyWith(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.w800,
    ),
  );
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});

  final Map<String, dynamic> course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final courseTitle =
        '${course['title'] ?? ModuleStrings.text(context, 'discipleship_course')}';
    final description = CourseJson.plain(course['description']);
    final age = '${course['age_category'] ?? 'all'}'.replaceAll('_', ' ');
    final audience = age == 'all'
        ? ModuleStrings.text(context, 'for_all_ages')
        : ModuleStrings.text(context, 'for_age').replaceFirst('{age}', age);
    final enrolled = CourseJson.isEnrolled(course);
    final completed = CourseJson.isCompleted(course);
    final progress = CourseJson.progress(course);
    final lessons = CourseJson.asInt(course['lessons_count']);
    final period = '${course['period_label'] ?? ''}';
    final availability = '${course['availability'] ?? 'open'}';

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              YouthThumbnail(
                url: MediaUrl.courseImage(course),
                size: 56,
                background: completed
                    ? AppColors.success.withValues(alpha: .12)
                    : AppColors.primaryLight,
                iconColor: completed ? AppColors.success : AppColors.primary,
                icon: completed
                    ? Icons.workspace_premium_outlined
                    : Icons.menu_book_outlined,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      courseTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        if (enrolled)
                          _Badge(
                            label: completed ? 'Completed' : 'Enrolled',
                            icon: completed
                                ? Icons.check_circle
                                : Icons.how_to_reg,
                            color: AppColors.success,
                          ),
                        if (availability == 'upcoming')
                          const _Badge(
                            label: 'Opens soon',
                            icon: Icons.lock_clock,
                            color: AppColors.warning,
                          ),
                        if (availability == 'closed')
                          const _Badge(
                            label: 'Closed',
                            icon: Icons.event_busy,
                            color: AppColors.warning,
                          ),
                        _Badge(
                          label: audience,
                          icon: Icons.people_outline,
                          color: AppColors.primary,
                        ),
                        if (lessons != null)
                          _Badge(
                            label:
                                '$lessons ${lessons == 1 ? 'lesson' : 'lessons'}',
                            icon: Icons.list_alt,
                            color: AppColors.primary,
                          ),
                        if (CourseJson.department(course).isNotEmpty)
                          _Badge(
                            label: CourseJson.department(course),
                            icon: Icons.account_tree_outlined,
                            color: AppColors.primary,
                          ),
                        // "Free", or the tuition of a paid course.
                        if ('${course['tuition_label'] ?? ''}'.isNotEmpty)
                          _Badge(
                            label: '${course['tuition_label']}',
                            icon: course['tuition_label'] == 'Free'
                                ? Icons.card_giftcard_outlined
                                : Icons.school_outlined,
                            color: AppColors.primary,
                          ),
                      ],
                    ),
                    if (enrolled) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: progress / 100,
                                minHeight: 8,
                                backgroundColor: AppColors.primaryLight,
                                color: completed
                                    ? AppColors.success
                                    : AppColors.primary,
                                semanticsLabel: 'Course progress',
                                semanticsValue: '$progress%',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '$progress%',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ] else if (description.isNotEmpty) ...[
                      const SizedBox(height: 9),
                      Text(
                        description,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                    if (period.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        period,
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(99),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}
