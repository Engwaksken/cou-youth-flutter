import 'dart:async';

import 'package:flutter/material.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/quiz_service.dart';
import '../widgets/youth_screen_scaffold.dart';
import '../widgets/youth_states.dart';

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.quizId, required this.service});

  final int quizId;
  final QuizService service;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  dynamic data;
  String? error;
  bool loading = true;
  bool submitting = false;
  final Map<String, dynamic> answers = {};
  Map<String, dynamic>? result;

  /// Final exams with a time limit count down and hand in by themselves.
  Timer? _timer;
  int? _secondsLeft;

  bool get _isExam => data?['kind'] == 'exam';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer(dynamic seconds) {
    _timer?.cancel();
    final left = seconds is int ? seconds : int.tryParse('${seconds ?? ''}');
    if (left == null || data?['can_submit'] == false) {
      _secondsLeft = null;
      return;
    }
    _secondsLeft = left;
    if (left <= 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _submit(auto: true));
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      final next = (_secondsLeft ?? 0) - 1;
      setState(() => _secondsLeft = next);
      if (next <= 0) {
        timer.cancel();
        _submit(auto: true);
      }
    });
  }

  String _clock(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = (s % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$sec' : '$m:$sec';
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final value = await widget.service.show(widget.quizId);
      if (!mounted) return;
      setState(() {
        data = value;
        loading = false;
      });
      if (_isExam) _startTimer(value['seconds_left']);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        // A locked exam says why, e.g. "opens once you have completed every lesson".
        error = e is ApiException ? e.message : '';
        loading = false;
      });
    }
  }

  Future<void> _submit({bool auto = false}) async {
    if (submitting) return;
    _timer?.cancel();
    if (auto && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Time is up. Your exam is being handed in.'),
        ),
      );
    }
    setState(() {
      submitting = true;
      _secondsLeft = null;
    });

    try {
      final value = await widget.service.submit(widget.quizId, answers);
      if (!mounted) return;
      final attempt = value['attempt'] is Map
          ? Map<String, dynamic>.from(value['attempt'] as Map)
          : <String, dynamic>{};
      setState(() => result = {...attempt, 'message': value['message']});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${value['message'] ?? 'Quiz submitted.'}')),
      );
      // Refresh the best score and attempts left.
      // Opening an exam starts its clock, so don't reopen it just to refresh.
      if (_isExam) {
        if (mounted) {
          setState(
            () => data = {...?data, 'can_submit': false, 'seconds_left': null},
          );
        }
        return;
      }
      try {
        final fresh = await widget.service.show(widget.quizId);
        if (mounted) setState(() => data = fresh);
      } catch (_) {
        // An exam with no attempts left can no longer be opened.
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The quiz could not be submitted. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = '${data?['quiz']?['title'] ?? 'Quiz'}';

    return YouthScreenScaffold(
      title: title,
      subtitle: 'Complete the questions and submit your answers when ready.',
      leading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (loading) {
      return const YouthLoading(label: 'Loading quiz…');
    }

    if (error != null) {
      return YouthErrorState(
        title: 'Quiz could not be opened',
        message: error!.isNotEmpty
            ? error!
            : 'Please check your connection and try again.',
        onRetry: _load,
      );
    }

    final questions = data?['quiz']?['questions'] as List? ?? const [];

    if (questions.isEmpty) {
      return const YouthEmptyState(
        icon: Icons.quiz_outlined,
        title: 'No quiz questions yet',
        message: 'Questions will appear here when they are available.',
      );
    }

    final passMark = data?['pass_mark'];
    final best = data?['best_percentage'];
    final remaining = data?['attempts_remaining'];
    final canSubmit = data?['can_submit'] != false && remaining != 0;
    final lastResult = result;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
      children: [
        if (lastResult != null) ...[
          _ResultCard(result: lastResult, passMark: passMark),
          const SizedBox(height: 14),
        ],
        if (_secondsLeft != null) ...[
          Semantics(
            liveRegion: _secondsLeft! % 60 == 0,
            label: 'Time left ${_clock(_secondsLeft!)}',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: _secondsLeft! <= 60
                    ? Theme.of(context).colorScheme.errorContainer
                    : AppColors.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer_outlined,
                    color: _secondsLeft! <= 60
                        ? Theme.of(context).colorScheme.onErrorContainer
                        : Colors.white,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Time left',
                      style: TextStyle(
                        color: _secondsLeft! <= 60
                            ? Theme.of(context).colorScheme.onErrorContainer
                            : Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _clock(_secondsLeft!),
                    style: TextStyle(
                      color: _secondsLeft! <= 60
                          ? Theme.of(context).colorScheme.onErrorContainer
                          : Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(
                _isExam ? Icons.school_outlined : Icons.quiz_outlined,
                color: AppColors.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  [
                    if (_isExam) 'Final exam',
                    '${questions.length} ${questions.length == 1 ? 'question' : 'questions'}',
                    if (passMark != null) 'pass mark $passMark%',
                    if (best != null) 'best $best%',
                    if (remaining != null)
                      '$remaining ${remaining == 1 ? 'attempt' : 'attempts'} left',
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (var index = 0; index < questions.length; index++) ...[
          _QuestionCard(
            number: index + 1,
            question: questions[index],
            selected: answers['${questions[index]['id']}']?.toString(),
            onChanged: (value) {
              setState(() {
                answers['${questions[index]['id']}'] = value;
              });
            },
          ),
          const SizedBox(height: 12),
        ],
        const SizedBox(height: 6),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: submitting || !canSubmit ? null : _submit,
            icon: submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
            label: Text(
              !canSubmit
                  ? (_isExam ? 'Exam closed' : 'Quiz closed')
                  : (submitting
                        ? 'Submitting…'
                        : (lastResult != null
                              ? 'Submit again'
                              : (_isExam ? 'Submit exam' : 'Submit quiz'))),
            ),
          ),
        ),
        if (_isExam && lastResult != null && lastResult['passed'] != true) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: submitting
                ? null
                : () {
                    setState(() {
                      answers.clear();
                      result = null;
                    });
                    _load();
                  },
            icon: const Icon(Icons.replay_rounded),
            label: const Text('Take the exam again'),
          ),
        ],
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
    required this.selected,
    required this.onChanged,
  });

  final int number;
  final dynamic question;
  final String? selected;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final rawOptions = question['options'] as List? ?? const [];
    final options = question['type'] == 'true_false' && rawOptions.isEmpty
        ? const ['True', 'False']
        : rawOptions.where((o) => '$o'.trim().isNotEmpty).toList();
    final isText = question['type'] == 'text';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '$number',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${question['question'] ?? ''}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (isText)
              TextField(
                decoration: const InputDecoration(hintText: 'Type your answer'),
                onChanged: onChanged,
              )
            else
              RadioGroup<String>(
                groupValue: selected,
                onChanged: onChanged,
                child: Column(
                  children: [
                    for (final option in options)
                      RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: option.toString(),
                        title: Text(
                          option.toString(),
                          style: const TextStyle(color: AppColors.textPrimary),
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
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.passMark});

  final Map<String, dynamic> result;
  final dynamic passMark;

  @override
  Widget build(BuildContext context) {
    final passed = result['passed'] == true;
    final color = passed ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(
            passed ? Icons.emoji_events_outlined : Icons.refresh_rounded,
            color: color,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You scored ${result['percentage'] ?? 0}%',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w900,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  passed
                      ? 'Well done, you passed.'
                      : 'The pass mark is ${passMark ?? 70}%. Review the lesson and try again.',
                  style: const TextStyle(color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
