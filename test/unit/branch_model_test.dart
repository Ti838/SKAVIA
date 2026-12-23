import 'package:flutter_test/flutter_test.dart';
import 'package:skavia/features/customer/data/models/branch_model.dart';

void main() {
  group('BranchModel 8-Branch & CORP->BIZ Compatibility', () {
    test('defaultBranches contains all 8 canonical SKAVIA branches', () {
      final codes = BranchModel.defaultBranches.map((b) => b.code).toList();
      expect(
        codes,
        equals(['HOME', 'TECH', 'AGRI', 'LOGI', 'DIGI', 'BIZ', 'CONS', 'EVNT']),
      );
    });

    test('fromJson normalizes legacy CORP code to BIZ', () {
      final model = BranchModel.fromJson({
        'branch_id': 'b3333333-3333-4333-8333-333333333333',
        'name': 'SKAVIA Corporate',
        'code': 'corp',
        'is_active': true,
      });
      expect(model.code, equals('BIZ'));
    });
  });
}
