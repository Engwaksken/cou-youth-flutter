import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/api/api_config.dart';
import '../core/theme/app_colors.dart';
import '../core/utils/external_links.dart';
import '../services/course_service.dart';
import '../services/quiz_service.dart';
import '../widgets/lesson_assignment_card.dart';
import '../widgets/youth_media.dart';
import '../widgets/youth_screen_scaffold.dart';
import 'quiz_screen.dart';

/// One lesson of an enrolled course, laid out in the recommended structure:
/// introduction, objectives, teaching, video, Bible references, activity,
/// reflection questions, memory verse, closing prayer, then the lesson quiz
/// and the assignment.
class LessonScreen extends StatefulWidget {
  const LessonScreen({
    super.key,
    required this.course,
    required this.initialIndex,
    required this.service,
  });

  final Map<String, dynamic> course;
  final int initialIndex;
  final CourseService service;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  late List<Map<String, dynamic>> _lessons;
  late int _index;
  bool _completing = false;

  bool get _courseOpen =>
      '${widget.course['availability'] ?? 'open'}' == 'open';

  @override
  void initState() {
    super.initState();
    _lessons = CourseJson.list(widget.course['lessons']);
    _index = widget.initialIndex.clamp(
      0,
      _lessons.isEmpty ? 0 : _lessons.length - 1,
    );
  }

  Map<String, dynamic> get _lesson =>
      _lessons.isEmpty ? <String, dynamic>{} : _lessons[_index];

  void _go(int index) {
    if (index < 0 || index >= _lessons.length) return;
    setState(() => _index = index);
  }

  void _snack(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _complete() async {
    final id = CourseJson.asInt(_lesson['id']);
    if (id == null || _completing) return;
    setState(() => _completing = true);
    try {
      final response = await widget.service.completeLesson(id);
      if (!mounted) return;
      setState(() => _lessons[_index] = {..._lesson, 'is_completed': true});
      _snack('${response['message'] ?? 'Lesson completed.'}');
      if (_index < _lessons.length - 1) _go(_index + 1);
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } catch (_) {
      if (mounted) {
        _snack('The lesson could not be marked complete. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  Future<void> _openQuiz(int quizId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            QuizScreen(quizId: quizId, service: QuizService(ApiConfig.client)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    final title = '${lesson['title'] ?? 'Lesson ${_index + 1}'}';
    final duration = '${lesson['duration_label'] ?? ''}';
    final done = lesson['is_completed'] == true;
    final sections = CourseJson.list(lesson['sections']);
    final fileUrl = '${lesson['media_file_url'] ?? ''}';
    final linkUrl = '${lesson['media_url'] ?? ''}';
    final mediaType = '${lesson['media_type'] ?? ''}';
    final quiz = lesson['quiz'] is Map
        ? Map<String, dynamic>.from(lesson['quiz'] as Map)
        : null;
    final assignment = lesson['assignment'] is Map
        ? Map<String, dynamic>.from(lesson['assignment'] as Map)
        : null;
    final lessonId = CourseJson.asInt(lesson['id']);

    // Teaching sections come before the video, the rest after it.
    const beforeMedia = {'introduction', 'objectives', 'body'};
    final first = sections
        .where((s) => beforeMedia.contains(s['key']))
        .toList();
    final rest = sections
        .where((s) => !beforeMedia.contains(s['key']))
        .toList();

    return YouthScreenScaffold(
      title: '${widget.course['title'] ?? 'Course'}',
      subtitle: 'Lesson ${_index + 1} of ${_lessons.length}',
      leading: IconButton(
        tooltip: 'Back to course',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                label: Text(done ? 'Completed' : 'Lesson ${_index + 1}'),
                avatar: Icon(
                  done ? Icons.check_circle : Icons.menu_book_outlined,
                  size: 18,
                  color: done ? AppColors.success : AppColors.primary,
                ),
              ),
              if (duration.isNotEmpty)
                Chip(
                  avatar: const Icon(Icons.schedule, size: 18),
                  label: Text(duration),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          if (sections.isEmpty && CourseJson.plain(lesson['body']).isNotEmpty)
            _TextSection(
              heading: 'Lesson',
              icon: Icons.menu_book_outlined,
              text: CourseJson.plain(lesson['body']),
            ),
          for (final section in first) _Section(section: section),
          if (_inlineMedia(mediaType, fileUrl, linkUrl) case final media?) ...[
            media,
            const SizedBox(height: 12),
          ] else if (fileUrl.isNotEmpty || linkUrl.isNotEmpty)
            Card(
              child: ListTile(
                leading: Icon(
                  _mediaIcon(mediaType),
                  color: AppColors.primary,
                  size: 32,
                ),
                title: Text(
                  mediaType == 'video' ||
                          mediaType == 'url' ||
                          mediaType.isEmpty
                      ? 'Video teaching'
                      : 'Lesson resource',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  fileUrl.isNotEmpty
                      ? '${lesson['media_name'] ?? 'Open the lesson file'}'
                      : 'Open the lesson link',
                ),
                trailing: const Icon(Icons.open_in_new),
                onTap: () => openExternalUrl(
                  context,
                  fileUrl.isNotEmpty ? fileUrl : linkUrl,
                ),
              ),
            ),
          for (final section in rest) _Section(section: section),
          if (quiz != null) ...[
            const SizedBox(height: 8),
            Card(
              color: AppColors.primaryFaint,
              child: ListTile(
                leading: Icon(Icons.quiz_outlined, color: AppColors.primary),
                title: const Text(
                  'Lesson quiz',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  '${quiz['title'] ?? ''} · pass mark ${widget.course['pass_mark'] ?? 70}%',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  final id = CourseJson.asInt(quiz['id']);
                  if (id != null) _openQuiz(id);
                },
              ),
            ),
          ],
          if (assignment != null && lessonId != null) ...[
            const SizedBox(height: 8),
            LessonAssignmentCard(
              key: ValueKey('assignment-$lessonId'),
              lessonId: lessonId,
              assignment: assignment,
              service: widget.service,
              canSubmit: _courseOpen,
              onSubmitted: (submission) => setState(() {
                _lessons[_index] = {
                  ..._lesson,
                  'assignment': {...assignment, 'submission': submission},
                };
              }),
            ),
          ],
          const SizedBox(height: 18),
          if (!done && _courseOpen)
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _completing ? null : _complete,
                icon: _completing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_completing ? 'Saving…' : 'Mark complete'),
              ),
            ),
          if (!_courseOpen && widget.course['locked_message'] != null)
            Text(
              '${widget.course['locked_message']}',
              style: const TextStyle(
                color: AppColors.warning,
                fontWeight: FontWeight.w700,
              ),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (_index > 0)
                OutlinedButton.icon(
                  onPressed: () => _go(_index - 1),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Previous'),
                ),
              const Spacer(),
              if (_index < _lessons.length - 1)
                OutlinedButton.icon(
                  onPressed: () => _go(_index + 1),
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Next'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Lesson pictures and videos shown in the lesson itself, or null for media
  /// that opens outside the app (PDFs, documents, audio, web pages).
  Widget? _inlineMedia(String type, String fileUrl, String linkUrl) {
    final file = MediaUrl.resolve(fileUrl);
    if (file != null && type == 'image') {
      return GestureDetector(
        onTap: () => showFullScreenImage(context, file),
        child: YouthNetworkImage(
          url: file,
          fit: BoxFit.contain,
          borderRadius: BorderRadius.circular(16),
        ),
      );
    }
    if (file != null && type == 'video') {
      return YouthVideoPlayer(key: ValueKey(file), url: file);
    }
    final link = MediaUrl.resolve(linkUrl);
    if (file == null && link != null) {
      final thumb = MediaUrl.youtubeThumbnail(link);
      if (thumb != null) {
        return ContentMediaView(
          key: ValueKey(link),
          item: {'external_url': link, 'embed_url': link, 'image_url': thumb},
        );
      }
    }
    return null;
  }

  IconData _mediaIcon(String type) => switch (type) {
    'audio' => Icons.headphones_outlined,
    'pdf' => Icons.picture_as_pdf_outlined,
    'document' => Icons.description_outlined,
    'image' => Icons.image_outlined,
    _ => Icons.play_circle_outline,
  };
}

class _Section extends StatelessWidget {
  const _Section({required this.section});
  final Map<String, dynamic> section;

  static const _icons = <String, IconData>{
    'introduction': Icons.flag_outlined,
    'objectives': Icons.track_changes_outlined,
    'body': Icons.menu_book_outlined,
    'bible_references': Icons.auto_stories_outlined,
    'practical_activity': Icons.groups_outlined,
    'reflection_questions': Icons.lightbulb_outline,
    'memory_verse': Icons.format_quote,
    'closing_prayer': Icons.volunteer_activism_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final key = '${section['key']}';
    final heading = key == 'objectives'
        ? 'By the end of this lesson you will'
        : '${section['heading'] ?? ''}';
    final icon = _icons[key] ?? Icons.notes;

    if (key == 'memory_verse') {
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'MEMORY VERSE',
              style: TextStyle(
                color: Colors.white70,
                fontWeight: FontWeight.w800,
                fontSize: 12,
                letterSpacing: .8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${section['text'] ?? ''}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontStyle: FontStyle.italic,
                height: 1.5,
              ),
            ),
          ],
        ),
      );
    }

    if (section['type'] == 'list') {
      final items = (section['items'] as List? ?? const [])
          .map((e) => '$e')
          .toList();
      final numbered = key == 'reflection_questions';
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Heading(icon: icon, text: heading),
              const SizedBox(height: 8),
              for (var i = 0; i < items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: numbered
                            ? Text(
                                '${i + 1}.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              )
                            : Icon(
                                key == 'objectives'
                                    ? Icons.check
                                    : Icons.bookmark_outline,
                                size: 18,
                                color: key == 'objectives'
                                    ? AppColors.success
                                    : AppColors.primary,
                              ),
                      ),
                      Expanded(
                        child: Text(
                          items[i],
                          style: const TextStyle(
                            height: 1.45,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return _TextSection(
      heading: heading,
      icon: icon,
      text: '${section['text'] ?? ''}',
    );
  }
}

class _TextSection extends StatelessWidget {
  const _TextSection({
    required this.heading,
    required this.icon,
    required this.text,
  });

  final String heading;
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Heading(icon: icon, text: heading),
          const SizedBox(height: 8),
          SelectableText(
            text,
            style: const TextStyle(height: 1.6, color: AppColors.textPrimary),
          ),
        ],
      ),
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 20, color: AppColors.primary),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ],
  );
}
