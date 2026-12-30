import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/core/utils/worker_placeholder.dart';

void main() {
  const placeholder = {
    'title': 'Citizen Member',
    'expected_rate': 0,
    'category_id': null,
    'verification_status': 'Pending',
  };

  test('submitting an NID does not turn a customer into a specialist', () {
    expect(enrolsAsWorker(placeholder), isFalse);
    expect(
      enrolsAsWorker({...placeholder, 'verification_status': 'Verified'}),
      isFalse,
    );
  });

  test('a filled-in profile still counts as a specialist', () {
    expect(enrolsAsWorker({...placeholder, 'expected_rate': 500}), isTrue);
    expect(enrolsAsWorker({...placeholder, 'title': 'Electrician'}), isTrue);
    expect(
      enrolsAsWorker({
        'title': 'Skilled Technician',
        'verification_status': 'Unverified',
      }),
      isFalse,
    );
  });
}
