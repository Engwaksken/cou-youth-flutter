import '../core/api/api_client.dart';
import '../core/api/api_config.dart';

/// What a certificate was earned for.
enum CertificateKind { course, event }

/// One certificate in "My Certificates": a finished course or an attended event.
class MemberCertificate {
  const MemberCertificate({
    required this.kind,
    required this.id,
    required this.title,
    required this.label,
    required this.number,
    this.issuedAt,
    this.details,
  });

  final CertificateKind kind;
  final int id;
  final String title;
  final String label;
  final String number;
  final DateTime? issuedAt;

  /// For events: the dates and venue.
  final String? details;

  bool get isEvent => kind == CertificateKind.event;

  factory MemberCertificate.fromJson(Map<String, dynamic> json) {
    final kind = '${json['kind']}' == 'event'
        ? CertificateKind.event
        : CertificateKind.course;
    final isEvent = kind == CertificateKind.event;
    // Older servers send course rows without "title": read it from the course.
    final course = json['course'];
    final fallbackTitle = course is Map ? '${course['title'] ?? ''}' : '';
    final title = '${json['title'] ?? fallbackTitle}'.trim();
    final details = json['details'];

    return MemberCertificate(
      kind: kind,
      id: (json['id'] as num).toInt(),
      title: title.isNotEmpty
          ? title
          : (isEvent ? 'Event certificate' : 'Course certificate'),
      label:
          '${json['label'] ?? (isEvent ? 'Certificate of attendance' : 'Certificate of completion')}',
      number: '${json['certificate_number'] ?? ''}',
      issuedAt: DateTime.tryParse(
        '${json['issued_at'] ?? json['created_at'] ?? ''}',
      )?.toLocal(),
      details: details is String && details.isNotEmpty ? details : null,
    );
  }
}

/// Short-lived links that open a certificate in the browser (no sign-in needed there).
class CertificateLinks {
  const CertificateLinks({required this.viewUrl, required this.pdfUrl});

  final String viewUrl;
  final String pdfUrl;
}

class CertificateService {
  CertificateService({ApiClient? api}) : api = api ?? ApiConfig.client;

  final ApiClient api;

  /// The member's course and event certificates, newest first.
  Future<List<MemberCertificate>> list() async {
    final response = await api.get('/certificates?include=events');
    final data = response['data'];
    if (data is! List) return const [];

    final certificates = data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => item['id'] is num)
        .map(MemberCertificate.fromJson)
        .toList();
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    certificates.sort(
      (a, b) => (b.issuedAt ?? epoch).compareTo(a.issuedAt ?? epoch),
    );
    return certificates;
  }

  /// Links to view, print or save the certificate as a PDF in the browser.
  Future<CertificateLinks> links(MemberCertificate certificate) async {
    final kind = certificate.isEvent ? 'event' : 'course';
    final response = await api.post(
      '/certificates/$kind/${certificate.id}/links',
      const {},
    );
    final data = response['data'];
    final map = data is Map ? data : response;
    final view = '${map['view_url'] ?? ''}';
    final pdf = '${map['pdf_url'] ?? ''}';
    if (view.isEmpty) {
      throw const ApiException(
        'This certificate could not be opened. Please try again.',
      );
    }
    return CertificateLinks(viewUrl: view, pdfUrl: pdf.isEmpty ? view : pdf);
  }
}
