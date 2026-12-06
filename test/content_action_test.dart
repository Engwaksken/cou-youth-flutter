import 'package:cou_youth_mobile/models/content_action.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads the action link the platform sends', () {
    final action = ContentAction.of({
      'action_link': {
        'url': 'https://www.forms.example.org/apply',
        'label': 'Register',
      },
    })!;
    expect(action.label, 'Register');
    expect(action.host, 'forms.example.org');
  });

  test('falls back to raw fields with a label that suits the post type', () {
    expect(
      ContentAction.of({
        'type': 'scholarship',
        'action_url': 'https://example.org',
      })!.label,
      'Apply now',
    );
    expect(
      ContentAction.of({
        'type': 'volunteering',
        'action_url': 'https://example.org',
      })!.label,
      'Sign up',
    );
  });

  test('no link or an unsafe link means no button', () {
    expect(ContentAction.of({'action_link': null}), isNull);
    expect(ContentAction.of({'action_url': 'javascript:alert(1)'}), isNull);
    expect(ContentAction.of({'title': 'News'}), isNull);
  });
}
