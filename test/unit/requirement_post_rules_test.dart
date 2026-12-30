import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/customer/domain/requirement_post_rules.dart';

void main() {
  bool canBid({
    bool worker = true,
    String? userId = 'me',
    String? submittedBy = 'someone',
    String postType = 'Job',
  }) => RequirementPostRules.canBid(
    isWorkerMode: worker,
    userId: userId,
    submittedBy: submittedBy,
    postType: postType,
  );

  test('a worker can bid on another person\'s request', () {
    expect(canBid(), isTrue);
    expect(canBid(postType: 'Service Request'), isTrue);
  });

  test('no bidding outside worker mode, signed out, or on own posts', () {
    expect(canBid(worker: false), isFalse);
    expect(canBid(userId: null), isFalse);
    expect(canBid(submittedBy: 'me'), isFalse);
  });

  test('a professional update is not open for bids', () {
    expect(canBid(postType: 'Professional Update'), isFalse);
  });

  test('the list filter matches the stored worker-post prefix', () {
    expect(RequirementPostRules.updateTitlePattern, '[Update] %');
  });
}
