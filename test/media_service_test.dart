import 'package:cou_youth_mobile/core/api/api_endpoint.dart';
import 'package:cou_youth_mobile/services/media_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the url the platform sends', () {
    expect(
      MediaService.fileUrl({
        'url': 'https://example.org/storage/media/a.jpg',
        'path': 'media/a.jpg',
      }),
      'https://example.org/storage/media/a.jpg',
    );
  });

  test('builds the address from the storage path on older platforms', () {
    expect(
      MediaService.fileUrl({'path': 'media/poster.jpg'}),
      '${ApiEndpoint.siteOrigin}/storage/media/poster.jpg',
    );
  });

  test('no file means no address', () {
    expect(MediaService.fileUrl({'title': 'Nothing'}), isNull);
  });

  test('images are recognised by type or mime type', () {
    expect(MediaService.isImage({'type': 'image'}), isTrue);
    expect(
      MediaService.isImage({'type': 'document', 'mime_type': 'image/png'}),
      isTrue,
    );
    expect(
      MediaService.isImage({'type': 'audio', 'mime_type': 'audio/mpeg'}),
      isFalse,
    );
  });
}
