import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import '../core/theme/app_colors.dart';
import '../services/course_service.dart';
import '../services/quiz_service.dart';
import '../widgets/youth_media.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';
import 'donation_checkout_screen.dart';
import 'lesson_screen.dart';
import 'quiz_screen.dart';

class CourseDetailScreen extends StatefulWidget {
  const CourseDetailScreen({
    super.key,
    required this.courseId,
    this.initialCourse,
    this.service,
  });

  final int courseId;
  final Map<String, dynamic>? initialCourse;

  /// For tests; the app uses the shared API client.
  final CourseService? service;

  @override
  State<CourseDetailScreen> createState() => _CourseDetailScreenState();
}

class _CourseDetailScreenState extends State<CourseDetailScreen> {
  late final CourseService _service;
  late Future<Map<String, dynamic>> _future;
  Map<String, dynamic>? _course;
  bool _enrolling = false;

  bool get _signedIn => (ApiConfig.client.authToken ?? '').trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _service = widget.service ?? CourseService(ApiConfig.client);
    _course = widget.initialCourse;
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final course = await _service.show(widget.courseId);
    if (mounted) setState(() => _course = course);
    return course;
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _future = future);
    await future;
  }

  void _snack(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _enrol() async {
    if (!_signedIn) {
      _snack('Please sign in to enrol in this course.');
      return;
    }
    if (_enrolling) return;
    setState(() => _enrolling = true);
    try {
      final response = await _service.enrol(widget.courseId);
      if (!mounted) return;
      // Show "Enrolled" straight away, then load the full lessons.
      setState(() {
        _course = {
          ...?_course,
          'is_enrolled': true,
          'enrolment': response['enrolment'] ?? {'progress_percent': 0},
        };
      });
      _snack('${response['message'] ?? 'You are enrolled in this course.'}');
      await _refresh();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } catch (_) {
      if (mounted) {
        _snack('You could not be enrolled right now. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  Future<void> _openLesson(Map<String, dynamic> course, int index) async {
    if (!CourseJson.isEnrolled(course)) {
      _snack(
        _signedIn
            ? 'Enrol in this course to open its lessons.'
            : 'Sign in and enrol to open the lessons.',
      );
      return;
    }
    final lessons = CourseJson.list(course['lessons']);
    if (index < 0 || index >= lessons.length) return;
    if (lessons[index]['locked'] == true) {
      _snack('${course['locked_message'] ?? 'This lesson is not open yet.'}');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LessonScreen(
          course: course,
          initialIndex: index,
          service: _service,
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _openQuiz(int quizId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            QuizScreen(quizId: quizId, service: QuizService(ApiConfig.client)),
      ),
    );
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return YouthScreenScaffold(
      title: 'Course details',
      subtitle: 'Learn, grow and track your discipleship journey.',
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
            final course = _course;
            if (course == null &&
                snapshot.connectionState == ConnectionState.waiting) {
              return const YouthLoading(label: 'Loading course…');
            }
            if (course == null) {
              final message = snapshot.error is ApiException
                  ? (snapshot.error as ApiException).message
                  : 'This course could not be loaded.';
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height * .6,
                    child: YouthErrorState(message: message, onRetry: _refresh),
                  ),
                ],
              );
            }
            return _content(context, course);
          },
        ),
      ),
    );
  }

  /// Paid course, tuition not yet paid: what that means for the certificate, and a Pay button.
  Widget _tuitionPanel(
    Map<String, dynamic> course,
    String title,
    Map<String, dynamic> tuition,
    Map<String, dynamic>? summary,
  ) {
    final balance = double.tryParse('${tuition['balance'] ?? ''}') ?? 0;
    final currency = '${tuition['currency'] ?? 'UGX'}';
    final amount = '$currency ${_money(balance)}';
    final finished = summary?['certificate_awaiting_payment'] == true;
    final pending = tuition['pending'] == true;

    final text = pending
        ? 'Your tuition payment is being confirmed. '
              '${finished ? 'Your certificate is issued as soon as it is confirmed.' : 'Keep learning: your certificate is issued when you finish.'}'
        : finished
        ? 'Course complete! Pay the tuition of $amount to receive your certificate.'
        : 'This is a paid course ($amount). You can study every lesson now; '
              'your certificate is issued once you finish and pay the tuition.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Notice(
          icon: pending
              ? Icons.hourglass_top_rounded
              : (finished ? Icons.workspace_premium_outlined : Icons.school_outlined),
          text: text,
        ),
        if (!pending && _signedIn) ...[
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: () => _payTuition(course, title, tuition),
            icon: const Icon(Icons.lock_outline),
            label: Text('Pay tuition · $amount'),
          ),
        ],
      ],
    );
  }

  Future<void> _payTuition(
    Map<String, dynamic> course,
    String title,
    Map<String, dynamic> tuition,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DonationCheckoutScreen(
          contribution: DonationCheckoutScreen.tuitionFor(
            courseId: widget.courseId,
            courseTitle: title,
            tuition: tuition,
          ),
        ),
      ),
    );
    // Pick up the payment and, once confirmed, the certificate.
    if (mounted) await _refresh();
  }

  static String _money(num value) {
    final digits = value.round().toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(',');
      out.write(digits[i]);
    }
    return out.toString();
  }

  Widget _content(BuildContext context, Map<String, dynamic> course) {
    final title = '${course['title'] ?? 'Discipleship course'}';
    final description = CourseJson.plain(course['description']);
    final age = '${course['age_category'] ?? 'all'}'.replaceAll('_', ' ');
    final lessons = CourseJson.list(course['lessons']);
    final quizzes = CourseJson.list(course['quizzes']);
    final exams = CourseJson.list(course['exams']);
    final enrolled = CourseJson.isEnrolled(course);
    final completed = CourseJson.isCompleted(course);
    final progress = CourseJson.progress(course);
    final summary = course['progress'] is Map
        ? Map<String, dynamic>.from(course['progress'] as Map)
        : null;
    final availability = '${course['availability'] ?? 'open'}';
    final period = '${course['period_label'] ?? ''}';
    final passMark = CourseJson.asInt(course['pass_mark']) ?? 70;
    final nextIndex = lessons.indexWhere((l) => l['is_completed'] != true);
    final hasExam = summary?['has_exam'] == true || exams.isNotEmpty;
    final cover = MediaUrl.courseImage(course);
    final tuition = course['tuition'] is Map
        ? Map<String, dynamic>.from(course['tuition'] as Map)
        : null;
    final tuitionLabel =
        '${tuition?['label'] ?? course['tuition_label'] ?? ''}'.trim();
    final department = CourseJson.department(course);
    final tutors = CourseJson.tutors(course);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        if (cover != null) ...[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: YouthNetworkImage(
              url: cover,
              borderRadius: BorderRadius.circular(16),
              fallbackIcon: Icons.menu_book_outlined,
            ),
          ),
          const SizedBox(height: 14),
        ],
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.menu_book_outlined,
                        color: AppColors.primary,
                        size: 30,
                      ),
                    ),
                    const Spacer(),
                    if (enrolled)
                      Chip(
                        avatar: Icon(
                          completed
                              ? Icons.workspace_premium
                              : Icons.how_to_reg,
                          size: 18,
                          color: AppColors.success,
                        ),
                        label: Text(completed ? 'Completed' : 'Enrolled'),
                        labelStyle: const TextStyle(
                          color: AppColors.success,
                          fontWeight: FontWeight.w800,
                        ),
                        backgroundColor: AppColors.success.withValues(
                          alpha: .1,
                        ),
                        side: BorderSide.none,
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      avatar: const Icon(Icons.people_outline, size: 16),
                      label: Text(age == 'all' ? 'All ages' : age),
                    ),
                    Chip(
                      avatar: const Icon(
                        Icons.workspace_premium_outlined,
                        size: 16,
                      ),
                      label: Text('Pass mark $passMark%'),
                    ),
                    if (period.isNotEmpty)
                      Chip(
                        avatar: const Icon(Icons.event_outlined, size: 16),
                        label: Text(period),
                      ),
                    if (department.isNotEmpty)
                      Chip(
                        avatar: const Icon(
                          Icons.account_tree_outlined,
                          size: 16,
                        ),
                        label: Text(department),
                      ),
                    if (tuitionLabel.isNotEmpty)
                      Chip(
                        avatar: Icon(
                          tuitionLabel == 'Free'
                              ? Icons.card_giftcard_outlined
                              : Icons.school_outlined,
                          size: 16,
                        ),
                        label: Text(
                          tuitionLabel == 'Free'
                              ? 'Free'
                              : 'Tuition $tuitionLabel',
                        ),
                      ),
                  ],
                ),
                if (tutors.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _TutorsRow(tutors: tutors),
                ],
                if (tuition != null &&
                    tuition['required'] == true &&
                    tuition['settled'] != true) ...[
                  const SizedBox(height: 12),
                  _tuitionPanel(course, title, tuition, summary),
                ],
                if (availability != 'open' &&
                    course['locked_message'] != null) ...[
                  const SizedBox(height: 12),
                  _Notice(
                    icon: availability == 'upcoming'
                        ? Icons.lock_clock
                        : Icons.event_busy,
                    text: '${course['locked_message']}',
                  ),
                ],
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.55,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                if (enrolled) ...[
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: progress / 100,
                            minHeight: 10,
                            backgroundColor: AppColors.primaryLight,
                            color: completed
                                ? AppColors.success
                                : AppColors.primary,
                            semanticsLabel: 'Course progress',
                            semanticsValue: '$progress%',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '$progress%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  if (summary != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      [
                        '${summary['lessons_done'] ?? 0} of ${summary['lessons_total'] ?? lessons.length} lessons done',
                        if (hasExam && summary['exam_score'] != null)
                          'exam score ${summary['exam_score']}%'
                        else if (!hasExam && summary['score'] != null)
                          'quiz score ${summary['score']}%',
                      ].join(' · '),
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    if (summary['passed'] == false &&
                        (summary['lessons_done'] ?? 0) ==
                            (summary['lessons_total'] ?? -1)) ...[
                      const SizedBox(height: 10),
                      _Notice(
                        icon: Icons.quiz_outlined,
                        text: hasExam
                            ? 'All lessons done. The final exam is open: pass it with $passMark% to get your certificate.'
                            : 'All lessons done. Reach $passMark% in the quizzes to get your certificate.',
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  if (lessons.isNotEmpty && availability != 'upcoming')
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _openLesson(
                          course,
                          nextIndex == -1 ? 0 : nextIndex,
                        ),
                        icon: Icon(
                          completed ? Icons.replay : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          completed
                              ? 'Review lessons'
                              : (progress == 0
                                    ? 'Start learning'
                                    : 'Continue learning'),
                        ),
                      ),
                    ),
                ] else
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _enrolling || availability == 'closed'
                          ? null
                          : _enrol,
                      icon: _enrolling
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.school_outlined),
                      label: Text(
                        availability == 'closed'
                            ? 'Enrolment closed'
                            : (_enrolling ? 'Enrolling…' : 'Enrol in course'),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (lessons.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'Lessons',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          for (var index = 0; index < lessons.length; index++) ...[
            _LessonTile(
              index: index,
              lesson: lessons[index],
              enrolled: enrolled,
              onTap: () => _openLesson(course, index),
            ),
            if (index != lessons.length - 1) const SizedBox(height: 8),
          ],
        ],
        if (enrolled && exams.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'Final exam',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          for (final exam in exams)
            _ExamTile(
              exam: exam,
              passMark: passMark,
              onOpen: () {
                final id = CourseJson.asInt(exam['id']);
                if (id != null) _openQuiz(id);
              },
            ),
        ],
        if (enrolled && quizzes.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(
            'Course quiz',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          for (final quiz in quizzes)
            Card(
              child: ListTile(
                leading: Icon(Icons.quiz_outlined, color: AppColors.primary),
                title: Text(
                  '${quiz['title'] ?? 'Quiz'}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text('Pass mark $passMark%'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  final id = CourseJson.asInt(quiz['id']);
                  if (id != null) _openQuiz(id);
                },
              ),
            ),
        ],
      ],
    );
  }
}

class _ExamTile extends StatelessWidget {
  const _ExamTile({
    required this.exam,
    required this.passMark,
    required this.onOpen,
  });

  final Map<String, dynamic> exam;
  final int passMark;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final unlocked = exam['unlocked'] == true;
    final best = CourseJson.asInt(exam['best_percentage']);
    final count = CourseJson.asInt(exam['questions_count']) ?? 0;
    final limit = '${exam['time_limit_label'] ?? ''}';
    final passed = best != null && best >= passMark;

    return Card(
      color: unlocked ? AppColors.primaryFaint : null,
      child: ListTile(
        onTap: unlocked ? onOpen : null,
        leading: Icon(
          unlocked ? Icons.school_outlined : Icons.lock_outline,
          color: unlocked ? AppColors.primary : AppColors.textMuted,
        ),
        title: Text(
          '${exam['title'] ?? 'Final exam'}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle: Text(
          unlocked
              ? [
                  '$count ${count == 1 ? 'question' : 'questions'}',
                  if (limit.isNotEmpty && limit != 'null') limit,
                  'pass mark $passMark%',
                  if (best != null) 'best $best%',
                ].join(' · ')
              : 'Opens once you have completed every lesson.',
        ),
        trailing: unlocked
            ? (passed
                  ? const Icon(Icons.verified, color: AppColors.success)
                  : const Icon(Icons.chevron_right_rounded))
            : null,
      ),
    );
  }
}

class _LessonTile extends StatelessWidget {
  const _LessonTile({
    required this.index,
    required this.lesson,
    required this.enrolled,
    required this.onTap,
  });

  final int index;
  final Map<String, dynamic> lesson;
  final bool enrolled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = lesson['is_completed'] == true;
    final locked = !enrolled || lesson['locked'] == true;
    final duration = '${lesson['duration_label'] ?? ''}';
    final hasQuiz = lesson['quiz'] is Map;
    final hasAssignment = lesson['assignment'] is Map;

    return Card(
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: done ? AppColors.success : AppColors.primaryLight,
          foregroundColor: done ? Colors.white : AppColors.primary,
          child: done
              ? const Icon(Icons.check, size: 20)
              : Text('${index + 1}'),
        ),
        title: Text(
          '${lesson['title'] ?? 'Lesson ${index + 1}'}',
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: duration.isEmpty && !hasQuiz && !hasAssignment
            ? null
            : Text(
                [
                  if (duration.isNotEmpty) duration,
                  if (hasQuiz) 'Quiz',
                  if (hasAssignment) 'Assignment',
                ].join(' · '),
              ),
        trailing: Icon(
          locked ? Icons.lock_outline : Icons.chevron_right_rounded,
          color: locked ? AppColors.textMuted : AppColors.primary,
          semanticLabel: locked ? 'Locked' : 'Open lesson',
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.warning.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.warning.withValues(alpha: .3)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.warning, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.textPrimary, height: 1.4),
          ),
        ),
      ],
    ),
  );
}


/// "Your tutor: …" with each tutor's photo, or their initial.
class _TutorsRow extends StatelessWidget {
  const _TutorsRow({required this.tutors});

  final List<({String name, String? photoUrl})> tutors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final names = tutors.map((t) => t.name).toList();
    final joined = names.length == 1
        ? names.first
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

    return Row(
      children: [
        for (final tutor in tutors.take(3))
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.primaryLight,
              foregroundImage: tutor.photoUrl == null
                  ? null
                  : NetworkImage(tutor.photoUrl!),
              child: Text(
                tutor.name.characters.first.toUpperCase(),
                style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        const SizedBox(width: 4),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: tutors.length == 1 ? 'Your tutor: ' : 'Your tutors: ',
              children: [
                TextSpan(
                  text: joined,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            style: theme.textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
