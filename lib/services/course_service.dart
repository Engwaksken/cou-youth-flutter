import 'package:cou_youth_mobile/core/api/api_client.dart';

class CourseService {
  CourseService(this.api);

  final ApiClient api;

  /// Published courses. Signed-in youth get `is_enrolled` and `enrolment`
  /// (progress) on each; [enrolledOnly] lists just the courses they are in.
  Future<List<Map<String, dynamic>>> list({bool enrolledOnly = false}) async {
    final response = await api.get(
      enrolledOnly ? '/courses?enrolled=1' : '/courses',
    );
    final data = response['data'];

    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    return <Map<String, dynamic>>[];
  }

  /// One course. Enrolled youth get every lesson in full with their progress.
  Future<Map<String, dynamic>> show(int id) async {
    final response = await api.get('/courses/$id');
    if (response['data'] is Map && response['title'] == null) {
      return Map<String, dynamic>.from(response['data'] as Map);
    }
    return response;
  }

  Future<Map<String, dynamic>> enrol(int id) async {
    return api.post('/courses/$id/enrol', <String, dynamic>{});
  }

  Future<Map<String, dynamic>> completeLesson(int id) async {
    return api.post('/lessons/$id/complete', <String, dynamic>{});
  }

  /// Hands in a lesson assignment: a written answer and/or a photo.
  Future<Map<String, dynamic>> submitAssignment(
    int lessonId, {
    String? body,
    List<int>? fileBytes,
    String? fileName,
  }) {
    final text = body?.trim() ?? '';
    return api.postMultipart(
      '/lessons/$lessonId/assignment',
      {if (text.isNotEmpty) 'body': text},
      fileField: fileBytes == null ? null : 'file',
      fileBytes: fileBytes,
      fileName: fileName,
    );
  }
}

/// Small helpers for reading course JSON.
class CourseJson {
  const CourseJson._();

  static int? asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('${value ?? ''}');
  }

  static bool isEnrolled(Map<String, dynamic> course) =>
      course['is_enrolled'] == true || course['enrolment'] is Map;

  static int progress(Map<String, dynamic> course) {
    final enrolment = course['enrolment'];
    if (enrolment is Map) return asInt(enrolment['progress_percent']) ?? 0;
    return 0;
  }

  static bool isCompleted(Map<String, dynamic> course) {
    final enrolment = course['enrolment'];
    return enrolment is Map && enrolment['completed_at'] != null;
  }

  static List<Map<String, dynamic>> list(dynamic raw) => raw is List
      ? raw
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
      : <Map<String, dynamic>>[];

  /// The course's department name, or '' when it has none.
  static String department(Map<String, dynamic> course) {
    final department = course['department'];
    return department is Map ? plain(department['name']) : '';
  }

  /// The course's tutors: names, with a photo URL when they have one.
  static List<({String name, String? photoUrl})> tutors(
    Map<String, dynamic> course,
  ) => [
    for (final tutor in list(course['tutors']))
      if (plain(tutor['name']).isNotEmpty)
        (
          name: plain(tutor['name']),
          photoUrl: plain(tutor['photo_url']).isEmpty
              ? null
              : plain(tutor['photo_url']),
        ),
  ];

  static String plain(dynamic value) => '${value ?? ''}'
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .trim();
}
