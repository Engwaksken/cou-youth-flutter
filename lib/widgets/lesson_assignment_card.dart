import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/api/api_client.dart';
import '../core/theme/app_colors.dart';
import '../services/course_service.dart';

/// A lesson's assignment: the instructions, the youth's hand-in and the
/// leader's verdict and feedback.
class LessonAssignmentCard extends StatefulWidget {
  const LessonAssignmentCard({
    super.key,
    required this.lessonId,
    required this.assignment,
    required this.service,
    required this.canSubmit,
    required this.onSubmitted,
    this.picker,
  });

  final int lessonId;
  final Map<String, dynamic> assignment;
  final CourseService service;

  /// False when the course is closed or not open yet.
  final bool canSubmit;

  /// Called with the saved submission so the lesson can update.
  final ValueChanged<Map<String, dynamic>> onSubmitted;

  /// For tests.
  final ImagePicker? picker;

  @override
  State<LessonAssignmentCard> createState() => _LessonAssignmentCardState();
}

class _LessonAssignmentCardState extends State<LessonAssignmentCard> {
  final _answer = TextEditingController();
  XFile? _photo;
  bool _sending = false;
  bool _editing = false;
  String? _error;

  Map<String, dynamic>? get _submission =>
      widget.assignment['submission'] is Map
      ? Map<String, dynamic>.from(widget.assignment['submission'] as Map)
      : null;

  String get _type => '${widget.assignment['submission_type'] ?? 'either'}';

  @override
  void initState() {
    super.initState();
    _answer.text = '${_submission?['body'] ?? ''}';
  }

  @override
  void dispose() {
    _answer.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await (widget.picker ?? ImagePicker()).pickImage(
        source: source,
        maxWidth: 2000,
        imageQuality: 80,
      );
      if (picked != null && mounted) setState(() => _photo = picked);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'The photo could not be added. Please try again.',
        );
      }
    }
  }

  Future<void> _send() async {
    final text = _answer.text.trim();
    if (_type == 'text' && text.isEmpty) {
      setState(() => _error = 'Write your answer before handing in.');
      return;
    }
    if (_type == 'file' &&
        _photo == null &&
        _submission?['file_name'] == null) {
      setState(() => _error = 'Add a photo of your work before handing in.');
      return;
    }
    if (_type == 'either' && text.isEmpty && _photo == null) {
      setState(() => _error = 'Write your answer or add a photo.');
      return;
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final bytes = await _photo?.readAsBytes();
      final response = await widget.service.submitAssignment(
        widget.lessonId,
        body: text,
        fileBytes: bytes,
        fileName: _photo?.name,
      );
      if (!mounted) return;
      final saved = response['submission'] is Map
          ? Map<String, dynamic>.from(response['submission'] as Map)
          : <String, dynamic>{'status': 'submitted', 'body': text};
      setState(() {
        _photo = null;
        _editing = false;
      });
      widget.onSubmitted(saved);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${response['message'] ?? 'Assignment handed in.'}'),
        ),
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Your assignment could not be sent. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final submission = _submission;
    final status = '${submission?['status'] ?? ''}';
    final approved = status == 'approved';
    final feedback = '${submission?['feedback'] ?? ''}'.trim();
    final required = widget.assignment['required'] == true;
    final showForm =
        widget.canSubmit &&
        !approved &&
        (submission == null || status == 'needs_changes' || _editing);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.assignment_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Assignment',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (submission != null)
                  _StatusChip(
                    status: status,
                    label: '${submission['status_label'] ?? status}',
                  )
                else if (required)
                  const _StatusChip(status: 'required', label: 'Required'),
              ],
            ),
            const SizedBox(height: 8),
            SelectableText(
              '${widget.assignment['instructions'] ?? ''}',
              style: const TextStyle(
                height: 1.55,
                color: AppColors.textPrimary,
              ),
            ),
            if (required && submission == null) ...[
              const SizedBox(height: 6),
              const Text(
                'Hand this in before marking the lesson complete.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
            if (feedback.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Feedback from your leader',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(feedback, style: const TextStyle(height: 1.45)),
                  ],
                ),
              ),
            ],
            if (submission != null && !showForm) ...[
              const SizedBox(height: 12),
              if ('${submission['body'] ?? ''}'.trim().isNotEmpty)
                Text(
                  '${submission['body']}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
              if (submission['file_name'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.attach_file, size: 18),
                      const SizedBox(width: 4),
                      Expanded(child: Text('${submission['file_name']}')),
                    ],
                  ),
                ),
              if (!approved && widget.canSubmit)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _editing = true),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Change my answer'),
                  ),
                ),
            ],
            if (showForm) ...[
              const SizedBox(height: 12),
              if (_type != 'file')
                TextField(
                  controller: _answer,
                  minLines: 4,
                  maxLines: 10,
                  maxLength: 20000,
                  decoration: InputDecoration(
                    labelText: 'Your answer',
                    hintText: _type == 'either'
                        ? 'Write your answer here, or add a photo'
                        : 'Write your answer here',
                    alignLabelWithHint: true,
                  ),
                ),
              if (_type != 'text') ...[
                if (_photo != null)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.image_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(_photo!.name, overflow: TextOverflow.ellipsis),
                    trailing: IconButton(
                      tooltip: 'Remove photo',
                      onPressed: () => setState(() => _photo = null),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _sending
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Take photo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _sending
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Choose photo'),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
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
                    _sending
                        ? 'Sending…'
                        : (submission == null
                              ? 'Hand in assignment'
                              : 'Hand in again'),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status, required this.label});

  final String status;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      'approved' => AppColors.success,
      'needs_changes' => Theme.of(context).colorScheme.error,
      _ => AppColors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}
